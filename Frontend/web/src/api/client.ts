export type SessionUser = {
  id: string;
  name: string;
  email: string;
  role: string;
  schoolId: string;
  schoolName: string;
  isDemo: boolean;
};
export type AuthSession = {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
  user: SessionUser;
};
export type Challenge = {
  mfaRequired: true;
  challengeId: string;
  expiresIn: number;
  demoCode?: string;
};
export type Workspace = {
  currentUser: SessionUser;
  school: Record<string, any>;
  revision: number;
  serverTime: string;
  config: Record<string, any>;
  [key: string]: any;
};
export type CommandResult = {
  workspace: Workspace;
  result: Record<string, any>;
  revision: number;
};
export class ApiError extends Error {
  constructor(
    public status: number,
    message: string,
  ) {
    super(message);
    this.name = "ApiError";
  }
}
const TOKEN_KEY = "sarathy-refresh-session-v1";
export const API_PROVIDER =
  import.meta.env.VITE_API_PROVIDER === "frappe" ? "frappe" : "rest";
export const API_BASE = import.meta.env.VITE_OFFLINE_DEMO === "true"
  ? ""
  : (import.meta.env.VITE_API_BASE_URL ?? "").trim();
export const requestId = () =>
  globalThis.crypto?.randomUUID?.() ??
  `web-${Date.now()}-${Math.random().toString(36).slice(2)}`;
export class ApiClient {
  readonly base: string;
  private accessToken: string | null = null;
  private refreshToken: string | null = null;
  private refreshing: Promise<AuthSession> | null = null;
  user: SessionUser | null = null;
  constructor(
    base: string,
    private transport: typeof fetch = (...args) => fetch(...args),
    readonly provider: "rest" | "frappe" = API_PROVIDER,
  ) {
    this.base =
      provider === "frappe"
        ? base
            .replace(/\/$/, "")
            .replace(/\/api\/method\/sarathy\.api\.dispatch$/, "")
        : base.replace(/\/$/, "").replace(/\/api\/v1$/, "") + "/api/v1";
    try {
      this.refreshToken = sessionStorage.getItem(TOKEN_KEY);
    } catch {
      /* Storage can be unavailable. */
    }
  }
  url(path: string) {
    return this.provider === "frappe"
      ? `${this.base}/api/method/sarathy.api.dispatch`
      : `${this.base}${path.startsWith("/") ? path : `/${path}`}`;
  }
  get canRestore() {
    return !!this.refreshToken;
  }
  get authenticated() {
    return !!this.accessToken;
  }
  get authorization() {
    return this.accessToken ? `Bearer ${this.accessToken}` : "";
  }
  private accept(session: AuthSession) {
    if (!["schoolAdmin", "superAdmin"].includes(session.user.role)) {
      // A mobile staff account must never acquire administrator UI privileges.
      const logoutBody = { refreshToken: session.refreshToken };
      void this.transport(this.url("/auth/logout"), {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${session.accessToken}`,
        },
        body: JSON.stringify(
          this.provider === "frappe"
            ? { path: "/auth/logout", method: "POST", body: logoutBody }
            : logoutBody,
        ),
      }).catch(() => {});
      throw new ApiError(
        403,
        "Use a school or platform administrator account here. Crew and family accounts use the Android app.",
      );
    }
    this.accessToken = session.accessToken;
    this.refreshToken = session.refreshToken;
    this.user = session.user;
    try {
      sessionStorage.setItem(TOKEN_KEY, session.refreshToken);
    } catch {
      /* Session works until reload. */
    }
    return session;
  }
  clear() {
    this.accessToken = null;
    this.refreshToken = null;
    this.user = null;
    try {
      sessionStorage.removeItem(TOKEN_KEY);
    } catch {
      /* no storage */
    }
  }
  async request<T>(
    path: string,
    options: RequestInit = {},
    retry = true,
  ): Promise<T> {
    const headers = new Headers(options.headers);
    if (options.body && !(options.body instanceof FormData))
      headers.set("Content-Type", "application/json");
    const publicAuth =
      /^\/auth\/(login|verify|refresh|recovery\/|invitations\/)/.test(path);
    if (publicAuth) headers.delete("Authorization");
    else if (this.accessToken)
      headers.set("Authorization", `Bearer ${this.accessToken}`);
    let response: Response;
    try {
      const init =
        this.provider === "frappe"
          ? {
              method: "POST",
              headers,
              signal: options.signal,
              body: JSON.stringify({
                path,
                method: options.method ?? "GET",
                body:
                  typeof options.body === "string"
                    ? JSON.parse(options.body)
                    : null,
              }),
            }
          : { ...options, headers };
      if (this.provider === "frappe")
        headers.set("Content-Type", "application/json");
      response = await this.transport(this.url(path), init);
    } catch {
      throw new ApiError(
        0,
        "Cannot reach the Sarathy server. Check your connection and try again; the last server response remains visible.",
      );
    }
    if (response.status === 401 && retry && this.refreshToken && !publicAuth) {
      await this.restore();
      return this.request<T>(path, options, false);
    }
    const envelope =
      response.status === 204 ? null : await response.json().catch(() => null);
    const body =
      this.provider === "frappe" ? (envelope?.message ?? envelope) : envelope;
    if (!response.ok) {
      const detail = body?.detail;
      const message =
        typeof detail === "string"
          ? detail
          : Array.isArray(detail)
            ? detail.map((e: any) => e.msg ?? "Invalid value").join("; ")
            : `Server request failed (${response.status}).`;
      if (response.status === 401 && !publicAuth) this.clear();
      throw new ApiError(response.status, message);
    }
    return body as T;
  }
  async login(contact: string, password: string) {
    const result = await this.request<AuthSession | Challenge>("/auth/login", {
      method: "POST",
      body: JSON.stringify({ contact, password }),
    });
    return "accessToken" in result ? this.accept(result) : result;
  }
  async verify(challengeId: string, code: string) {
    return this.accept(
      await this.request<AuthSession>("/auth/verify", {
        method: "POST",
        body: JSON.stringify({ challengeId, code }),
      }),
    );
  }
  async restore() {
    if (!this.refreshToken) throw new ApiError(401, "Sign in to continue.");
    if (!this.refreshing)
      this.refreshing = this.request<AuthSession>(
        "/auth/refresh",
        {
          method: "POST",
          body: JSON.stringify({ refreshToken: this.refreshToken }),
        },
        false,
      )
        .then((s) => this.accept(s))
        .catch((e) => {
          this.clear();
          throw e;
        })
        .finally(() => {
          this.refreshing = null;
        });
    return this.refreshing;
  }
  async logout() {
    try {
      if (this.refreshToken)
        await this.request("/auth/logout", {
          method: "POST",
          body: JSON.stringify({ refreshToken: this.refreshToken }),
        });
    } finally {
      this.clear();
    }
  }
  workspace() {
    return this.request<Workspace>("/workspace");
  }
  lastInvitation: Record<string, any> | null = null;
  async command(
    name: string,
    payload: Record<string, unknown>,
    expectedVersion?: number,
  ) {
    const response = await this.request<CommandResult>("/commands", {
      method: "POST",
      body: JSON.stringify({
        name,
        payload,
        idempotencyKey: requestId(),
        ...(expectedVersion === undefined ? {} : { expectedVersion }),
      }),
    });
    if (response.result?.invitation)
      this.lastInvitation = response.result.invitation;
    return response;
  }
  recovery(contact: string) {
    return this.request<Record<string, any>>("/auth/recovery/request", {
      method: "POST",
      body: JSON.stringify({ contact }),
    });
  }
  password(oldPassword: string, newPassword: string) {
    return this.request("/auth/password", {
      method: "POST",
      body: JSON.stringify({ oldPassword, newPassword }),
    });
  }
  search(q: string) {
    return this.request<Record<string, any>>(
      "/maps/search?q=" + encodeURIComponent(q),
    );
  }
  async documentFile(id: string) {
    const response = await this.transport(
      this.provider === "frappe"
        ? `${this.base}/api/method/sarathy.api.download_document?document_id=${encodeURIComponent(id)}`
        : this.url(`/documents/${encodeURIComponent(id)}/file`),
      { headers: { Authorization: this.authorization } },
    );
    if (!response.ok)
      throw new ApiError(
        response.status,
        "The document could not be opened. Refresh your session and try again.",
      );
    return response.blob();
  }
  private async uploadFrappeDocument(
    documentId: string,
    file: File,
  ): Promise<Workspace> {
    const body = new FormData();
    body.set("file", file);
    body.set("document_id", documentId);
    let response: Response;
    try {
      response = await this.transport(
        `${this.base}/api/method/sarathy.api.upload_document`,
        {
          method: "POST",
          headers: { Authorization: this.authorization },
          body,
        },
      );
    } catch {
      throw new ApiError(
        0,
        "Document upload could not reach the server. Please retry.",
      );
    }
    const result = await response.json().catch(() => null);
    const value = result?.message ?? result;
    if (!response.ok)
      throw new ApiError(
        response.status,
        value?.detail ?? "Document upload failed.",
      );
    return value.workspace ?? value;
  }
  uploadDocument(documentId: string, file: File) {
    const data = new FormData();
    data.set("file", file);
    if (this.provider === "frappe")
      return this.uploadFrappeDocument(documentId, file);
    return this.request<Workspace>(
      `/documents/${encodeURIComponent(documentId)}/file`,
      { method: "PUT", body: data },
    );
  }
}
export const pendingFiles = new Map<string, File>();
export function rememberFile(file: File) {
  const key = `upload:${requestId()}:${file.name}`;
  pendingFiles.set(key, file);
  return key;
}
