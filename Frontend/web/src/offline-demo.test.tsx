// @vitest-environment jsdom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { cleanup, fireEvent, render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import "@testing-library/jest-dom/vitest";
import App from "./App";
import { initialState } from "./model";
import { DEMO_STORAGE, parseDemoState, readDemoState, writeDemoState } from "./offline-demo";

beforeEach(() => {
  vi.stubGlobal("localStorage", window.localStorage);
  vi.stubGlobal("sessionStorage", window.sessionStorage);
  localStorage.clear();
  sessionStorage.clear();
});
afterEach(() => { cleanup(); vi.restoreAllMocks(); });

describe("interconnected offline administrator demo", () => {
  it("retains a school's edited profile across sign-out, other role login and app reload", async () => {
    sessionStorage.setItem("sarathy-web-role", "School Administrator");
    const user = userEvent.setup();
    let view = render(<App api={null} />);
    await user.click(screen.getByRole("button", { name: "School Settings" }));
    await user.clear(screen.getByLabelText("School name"));
    await user.type(screen.getByLabelText("School name"), "St. Carlos Offline QA");
    await user.click(screen.getByRole("button", { name: "Save school profile" }));
    expect(readDemoState()?.schools[0].name).toBe("St. Carlos Offline QA");
    await user.click(screen.getByRole("button", { name: /Dr\. Meera Nair School admin$/ }));
    await user.click(within(screen.getByRole("dialog")).getByRole("button", { name: /Sign out \/ switch demo role/ }));
    expect(screen.getByRole("heading", { name: "Welcome back." })).toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: "Platform admin" }));
    await user.click(screen.getByRole("button", { name: /Fill demo credentials/ }));
    await user.click(screen.getByRole("button", { name: "Continue securely" }));
    await user.type(screen.getByLabelText("Six-digit demonstration code"), "246810");
    await user.click(screen.getByRole("button", { name: "Verify & open workspace" }));
    await user.click(screen.getByRole("button", { name: "Schools" }));
    expect(screen.getByRole("button", { name: "St. Carlos Offline QA" })).toBeInTheDocument();
    view.unmount();
    view = render(<App api={null} />);
    await user.click(screen.getByRole("button", { name: "Schools" }));
    expect(screen.getByRole("button", { name: "St. Carlos Offline QA" })).toBeInTheDocument();
    expect(readDemoState()?.audit.some((entry) => entry.action === "School profile updated")).toBe(true);
    view.unmount();
  });

  it("refreshes another open role tab from the same local school dataset", () => {
    sessionStorage.setItem("sarathy-web-role", "School Administrator");
    render(<App api={null} />);
    const saved = initialState();
    saved.schools[0].status = "Suspended";
    saved.config.schoolName = "A shared offline school";
    writeDemoState(saved);
    fireEvent(window, new StorageEvent("storage", { key: DEMO_STORAGE, newValue: JSON.stringify(saved) }));
    expect(screen.getByText("School operations are suspended.")).toBeInTheDocument();
    expect(readDemoState()?.config.schoolName).toBe("A shared offline school");
  });

  it("recovers a corrupt local snapshot and never treats a connected snapshot as demo data", () => {
    expect(parseDemoState('{"schools":')).toBeNull();
    expect(parseDemoState(JSON.stringify({ ...initialState(), trips: {} }))).toBeNull();
    expect(parseDemoState(JSON.stringify({ ...initialState(), remote: { connected: true } }))).toBeNull();
    localStorage.setItem(DEMO_STORAGE, "broken JSON");
    sessionStorage.setItem("sarathy-web-role", "School Administrator");
    render(<App api={null} />);
    expect(screen.getByRole("heading", { name: /Good morning/ })).toBeInTheDocument();
    expect(readDemoState()?.buses.length).toBeGreaterThan(0);
    const recovery = Object.keys(localStorage).find((key) => key.startsWith(`${DEMO_STORAGE}-recovery-`));
    expect(recovery).toBeTruthy();
    expect(localStorage.getItem(recovery!)).toBe("broken JSON");
    expect(screen.getByRole("button", { name: "Download previous save" })).toBeInTheDocument();
  });
});
