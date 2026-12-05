// @vitest-environment jsdom
import { beforeEach, describe, expect, it, vi } from "vitest";
import { ApiClient, ApiError } from "./client";
import { session, workspace, json } from "./testFixtures";
beforeEach(() => {
  vi.stubGlobal("sessionStorage", window.sessionStorage);
  sessionStorage.clear();
});
describe("authoritative API sessions", () => {
  it("uses native Frappe RPC and the server's actual administrator role after MFA", async () => {
    const fetcher = vi
      .fn()
      .mockResolvedValueOnce(
        json({
          message: {
            mfaRequired: true,
            challengeId: "challenge",
            demoCode: "246810",
          },
        }),
      )
      .mockResolvedValueOnce(json({ message: session("superAdmin") }));
    const api = new ApiClient("http://school.test:8001", fetcher, "frappe");
    expect(await api.login("platform@sarathy.demo", "password")).toMatchObject({
      challengeId: "challenge",
    });
    await api.verify("challenge", "246810");
    expect(api.user?.role).toBe("superAdmin");
    expect(fetcher.mock.calls[0][0]).toBe(
      "http://school.test:8001/api/method/sarathy.api.dispatch",
    );
    expect(JSON.parse(fetcher.mock.calls[0][1].body)).toEqual({
      path: "/auth/login",
      method: "POST",
      body: { contact: "platform@sarathy.demo", password: "password" },
    });
    expect(
      new Headers(fetcher.mock.calls[0][1].headers).has("Authorization"),
    ).toBe(false);
  });
  it("refreshes an expired bearer without sending it to the public refresh method", async () => {
    let workspaceCalls = 0;
    const calls: { path: string; auth: string | null }[] = [];
    const fetcher = vi.fn(async (_url: any, init: any) => {
      const req = JSON.parse(init.body);
      calls.push({
        path: req.path,
        auth: new Headers(init.headers).get("Authorization"),
      });
      if (req.path === "/auth/login") return json({ message: session() });
      if (req.path === "/auth/refresh")
        return json({
          message: {
            ...session(),
            accessToken: "access-two",
            refreshToken: "refresh-two",
          },
        });
      if (req.path === "/workspace")
        return ++workspaceCalls === 1
          ? json({ message: { detail: "Expired" } }, 401)
          : json({ message: workspace() });
      throw Error("Unexpected request");
    });
    const api = new ApiClient("http://school.test", fetcher, "frappe");
    await api.login("admin", "password");
    expect((await api.workspace()).revision).toBe(4);
    expect(calls).toEqual([
      { path: "/auth/login", auth: null },
      { path: "/workspace", auth: "Bearer access-one" },
      { path: "/auth/refresh", auth: null },
      { path: "/workspace", auth: "Bearer access-two" },
    ]);
    expect(sessionStorage.getItem("sarathy-refresh-session-v1")).toBe(
      "refresh-two",
    );
  });
  it("preserves a denied save's status and human-readable detail", async () => {
    const fetcher = vi
      .fn()
      .mockResolvedValue(
        json({ message: { detail: "The school is suspended." } }, 403),
      );
    const api = new ApiClient("http://school.test", fetcher, "frappe");
    await expect(
      api.command("route.save", { name: "New route" }, 4),
    ).rejects.toMatchObject({
      status: 403,
      message: "The school is suspended.",
    });
    const req = JSON.parse(fetcher.mock.calls[0][1].body);
    expect(req.body).toMatchObject({ name: "route.save", expectedVersion: 4 });
    expect(req.body).not.toHaveProperty("workspace");
  });
  it("does not turn a mobile crew login into a school administrator session", async () => {
    const fetcher = vi
      .fn()
      .mockResolvedValue(json({ message: session("driver") }));
    const api = new ApiClient("http://school.test", fetcher, "frappe");
    await expect(api.login("driver", "password")).rejects.toBeInstanceOf(
      ApiError,
    );
    expect(api.authenticated).toBe(false);
    expect(api.user).toBeNull();
    expect(sessionStorage.length).toBe(0);
  });
  it("retrieves the requested dark style over the same RPC contract", async () => {
    const style = {
      version: 8,
      sources: {
        osm: { type: "vector", url: "https://tiles.openfreemap.org/planet" },
      },
      layers: [],
    };
    const fetcher = vi.fn().mockResolvedValue(json({ message: style }));
    const api = new ApiClient("http://school.test", fetcher, "frappe");
    expect(await api.request("/maps/style.json?theme=dark")).toEqual(style);
    expect(JSON.parse(fetcher.mock.calls[0][1].body)).toEqual({
      path: "/maps/style.json?theme=dark",
      method: "GET",
      body: null,
    });
  });
  it("sends actual document bytes to the authenticated Frappe multipart method", async () => {
    const fetcher = vi
      .fn()
      .mockResolvedValueOnce(json({ message: session() }))
      .mockResolvedValueOnce(json({ message: workspace() }));
    const api = new ApiClient("http://school.test", fetcher, "frappe");
    await api.login("admin", "password");
    const file = new File(["%PDF-1.7"], "insurance.pdf", {
      type: "application/pdf",
    });
    await api.uploadDocument("doc-real", file);
    const [url, init] = fetcher.mock.calls[1];
    expect(url).toBe(
      "http://school.test/api/method/sarathy.api.upload_document",
    );
    expect(new Headers(init.headers).get("Authorization")).toBe(
      "Bearer access-one",
    );
    expect((init.body as FormData).get("file")).toBe(file);
    expect((init.body as FormData).get("document_id")).toBe("doc-real");
  });
});
