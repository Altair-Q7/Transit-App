// @vitest-environment jsdom
import { afterEach, beforeEach, describe, it, expect, vi } from "vitest";
import {
  cleanup,
  render,
  screen,
  within,
  waitFor,
} from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import "@testing-library/jest-dom/vitest";
import App from "./App";
import { ApiClient } from "./api/client";
import { workspace, session, json } from "./api/testFixtures";
vi.mock("./ConnectedMap", () => ({
  default: () => <div role="img" aria-label="Connected OSM map" />,
  RouteMapEditor: () => null,
}));
afterEach(cleanup);
beforeEach(() => {
  vi.stubGlobal("localStorage", window.localStorage);
  vi.stubGlobal("sessionStorage", window.sessionStorage);
  localStorage.clear();
  sessionStorage.clear();
});
async function login(fetcher: typeof fetch) {
  const user = userEvent.setup();
  const api = new ApiClient("http://school.test", fetcher, "frappe");
  render(<App api={api} />);
  await user.click(
    screen.getByRole("button", { name: /Fill demo credentials/ }),
  );
  await user.click(screen.getByRole("button", { name: "Continue securely" }));
  await user.type(
    screen.getByLabelText("Six-digit verification code"),
    "246810",
  );
  await user.click(
    screen.getByRole("button", { name: "Verify & open workspace" }),
  );
  await screen.findByRole("heading", { name: /Welcome, Test/ });
  return user;
}
function server() {
  return vi.fn(async (_url: any, init: any) => {
    const request = JSON.parse(init.body);
    if (request.path === "/auth/login")
      return json({
        message: { mfaRequired: true, challengeId: "mfa", demoCode: "246810" },
      });
    if (request.path === "/auth/verify") return json({ message: session() });
    if (request.path === "/workspace") return json({ message: workspace() });
    if (request.path === "/commands")
      return json(
        { message: { detail: "This account cannot save the announcement." } },
        403,
      );
    throw Error(request.path);
  });
}
describe("connected administrator UI", () => {
  it("keeps a denied announcement open, preserves the last snapshot and never claims it was saved", async () => {
    const fetcher = server();
    const user = await login(fetcher);
    await user.click(screen.getByRole("button", { name: "Announcements" }));
    await user.click(screen.getByRole("button", { name: "New announcement" }));
    const dialog = screen.getByRole("dialog");
    await user.type(
      within(dialog).getByLabelText("Announcement title"),
      "Unsaved announcement",
    );
    await user.type(
      within(dialog).getByLabelText("Message"),
      "Testing a rejected save.",
    );
    await user.click(
      within(dialog).getByRole("button", { name: "Save announcement draft" }),
    );
    await waitFor(() =>
      expect(screen.getByRole("alert")).toHaveTextContent(
        "This account cannot save",
      ),
    );
    expect(screen.getByRole("dialog")).toBeInTheDocument();
    expect(within(dialog).getByLabelText("Announcement title")).toHaveValue(
      "Unsaved announcement",
    );
    expect(screen.queryByText(/saved to Sarathy/)).not.toBeInTheDocument();
    expect(localStorage.getItem("sarathy-web-local-v2")).toBeNull();
  });
  it("shows genuine staff confirmations as read-only and retains the permanent database", async () => {
    const user = await login(server());
    await user.click(screen.getByRole("button", { name: "View trip-real" }));
    let dialog = screen.getByRole("dialog");
    expect(
      within(dialog).getByText("Awaiting driver presence"),
    ).toBeInTheDocument();
    expect(
      within(dialog).queryByRole("button", { name: /Simulate/ }),
    ).not.toBeInTheDocument();
    await user.click(
      within(dialog).getByRole("button", { name: "Close dialog" }),
    );
    await user.click(
      screen.getByRole("button", {
        name: /Test School Administrator School administrator/,
      }),
    );
    dialog = screen.getByRole("dialog");
    expect(
      within(dialog).getByRole("button", {
        name: /Permanent database retained/,
      }),
    ).toBeDisabled();
  });
});
