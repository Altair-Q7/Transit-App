// @vitest-environment node
import { describe, expect, it, vi } from "vitest";
import { runInNewContext } from "node:vm";
import { serviceWorkerSource } from "../scripts/offline-demo-plugin";

function worker() {
  const handlers = new Map<string, (event: any) => void>();
  const cache = { addAll: vi.fn(async () => {}), match: vi.fn(async () => "cached demo") };
  const fetch = vi.fn(async () => "fresh online page");
  const caches = { open: vi.fn(async () => cache), keys: vi.fn(async () => []), delete: vi.fn() };
  runInNewContext(serviceWorkerSource("sarathy-offline-demo-test", ["index.html", "assets/app.js", "fonts/Poppins-Regular.ttf"]), {
    URL, Set, Promise, caches, fetch,
    self: {
      location: { origin: "https://demo.school.test" },
      registration: { scope: "https://demo.school.test/demo/" },
      addEventListener: (type: string, handler: (event: any) => void) => handlers.set(type, handler),
      skipWaiting: vi.fn(), clients: { claim: vi.fn() },
    },
  });
  return { handlers, cache, caches, fetch };
}
function request(url: string, options: { method?: string; auth?: boolean; mode?: string } = {}) {
  return { url, method: options.method ?? "GET", mode: options.mode ?? "cors", headers: new Headers(options.auth ? { Authorization: "Bearer private" } : {}) };
}

describe("offline app-shell privacy boundary", () => {
  it("never handles authenticated, API, external, query or write requests", () => {
    const { handlers, caches, fetch } = worker();
    for (const req of [
      request("https://demo.school.test/api/method/sarathy.api.dispatch"),
      request("https://demo.school.test/demo/assets/app.js", { auth: true }),
      request("https://demo.school.test/demo/index.html?accessToken=private"),
      request("https://maps.external.test/tile"),
      request("https://demo.school.test/demo/index.html", { method: "POST" }),
      request("https://demo.school.test/private/files/document.pdf"),
    ]) {
      const respondWith = vi.fn();
      handlers.get("fetch")!({ request: req, respondWith });
      expect(respondWith).not.toHaveBeenCalled();
    }
    expect(caches.open).not.toHaveBeenCalled();
    expect(fetch).not.toHaveBeenCalled();
  });

  it("uses the prebuilt shell offline and never saves a network HTML response", async () => {
    const { handlers, cache, fetch } = worker();
    fetch.mockRejectedValueOnce(new Error("offline"));
    let response: Promise<unknown> | undefined;
    handlers.get("fetch")!({
      request: request("https://demo.school.test/demo/", { mode: "navigate" }),
      respondWith: (value: Promise<unknown>) => { response = value; },
    });
    expect(await response).toBe("cached demo");
    expect(cache.match).toHaveBeenCalledWith("https://demo.school.test/demo/index.html");
    expect(cache.addAll).not.toHaveBeenCalled();
  });
});
