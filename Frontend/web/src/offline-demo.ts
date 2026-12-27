import { initialState, type Role, type State } from "./model";

/** A demo build always stays local, even if a developer's .env has an API URL. */
export const OFFLINE_DEMO = import.meta.env.VITE_OFFLINE_DEMO === "true";
export const DEMO_STORAGE = "sarathy-web-local-v2";
export const DEMO_ROLE_STORAGE = "sarathy-web-role";
export const OFFLINE_SHELL_EVENT = "sarathy-offline-shell";
const CACHE_PREFIX = "sarathy-offline-demo-";
let shellReady = false;
export const offlineShellReady = () => shellReady;
let recoveryKey: string | null = null;
export const demoRecoveryKey = () => recoveryKey;

export function readDemoRole(): Role | null {
  try {
    const role = sessionStorage.getItem(DEMO_ROLE_STORAGE);
    return role === "School Administrator" ||
      role === "Platform Super Administrator"
      ? role
      : null;
  } catch {
    return null;
  }
}

export function parseDemoState(saved: string | null): State | null {
  if (!saved) return null;
  try {
    const value = JSON.parse(saved) as State;
    const seed = initialState();
    if (!value || typeof value !== "object" || value.remote) return null;
    // Keep the existing v2 storage key and all user-created records. Optional
    // fields added in later releases inherit defaults instead of resetting data.
    for (const key of [
      "schools", "admins", "staff", "buses", "routes", "students", "trips",
      "notices", "incidents", "records", "audit",
    ] as const) {
      if (!Array.isArray(value[key])) return null;
      if (value[key].some((record) => !record || typeof record.id !== "string"))
        return null;
    }
    if (!value.schools.length || !value.config ||
      typeof value.config.schoolName !== "string") return null;
    return {
      ...seed,
      ...value,
      config: { ...seed.config, ...value.config },
    };
  } catch {
    return null;
  }
}

export function readDemoState(): State | null {
  try {
    return parseDemoState(localStorage.getItem(DEMO_STORAGE));
  } catch {
    return null;
  }
}

export function writeDemoState(state: State): boolean {
  if (state.remote) return false;
  try {
    const previous = localStorage.getItem(DEMO_STORAGE);
    if (previous && !parseDemoState(previous)) {
      // Preserve an unreadable or incompatible save before restoring seed data.
      // If storage is full, keep the old bytes and use this session in memory.
      const key = `${DEMO_STORAGE}-recovery-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
      localStorage.setItem(key, previous);
      recoveryKey = key;
    }
    localStorage.setItem(DEMO_STORAGE, JSON.stringify(state));
    return true;
  } catch {
    return false;
  }
}

function announceShell(ready: boolean) {
  shellReady = ready;
  window.dispatchEvent(new CustomEvent(OFFLINE_SHELL_EVENT, { detail: ready }));
}

/** Register only the dedicated static demo shell, never a connected API cache. */
export async function configureOfflineShell(): Promise<void> {
  if (!import.meta.env.PROD || !("serviceWorker" in navigator)) return;
  if (!OFFLINE_DEMO) {
    // A later connected build served at the same origin must shed our demo SW.
    const registrations = await navigator.serviceWorker.getRegistrations();
    for (const registration of registrations) {
      const worker = registration.active ?? registration.waiting ?? registration.installing;
      if (worker?.scriptURL.endsWith("/offline-demo-sw.js"))
        await registration.unregister();
    }
    if ("caches" in window) {
      const keys = await caches.keys();
      await Promise.all(keys.filter((key) => key.startsWith(CACHE_PREFIX))
        .map((key) => caches.delete(key)));
    }
    return;
  }
  try {
    const registration = await navigator.serviceWorker.register(
      new URL("offline-demo-sw.js", document.baseURI).href,
      { scope: new URL(".", document.baseURI).pathname },
    );
    const reportReady = () => announceShell(!!registration.active);
    if (registration.active) reportReady();
    registration.addEventListener("updatefound", () => {
      registration.installing?.addEventListener("statechange", reportReady);
    });
    await navigator.serviceWorker.ready;
    announceShell(true);
  } catch {
    announceShell(false);
  }
}
