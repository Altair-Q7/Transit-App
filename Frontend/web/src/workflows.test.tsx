// @vitest-environment jsdom
import { afterEach, beforeEach, describe, it, expect, vi } from "vitest";
import { cleanup, render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import "@testing-library/jest-dom/vitest";
import App from "./App";

afterEach(cleanup);
beforeEach(() => {
  // Node 26 exposes an optional host localStorage getter. Use the browser
  // environment's storage rather than that unrelated Node host API.
  vi.stubGlobal("localStorage", window.localStorage);
  vi.stubGlobal("sessionStorage", window.sessionStorage);
  localStorage.clear();
  sessionStorage.clear();
});
describe("local administrator workflows", () => {
  it("requires demo MFA after password sign in", async () => {
    const user = userEvent.setup();
    render(<App />);
    await user.click(
      screen.getByRole("button", { name: /Fill demo credentials/ }),
    );
    await user.click(screen.getByRole("button", { name: "Continue securely" }));
    expect(
      screen.getByRole("heading", { name: "One more step." }),
    ).toBeInTheDocument();
    await user.type(
      screen.getByLabelText("Six-digit demonstration code"),
      "111111",
    );
    await user.click(
      screen.getByRole("button", { name: "Verify & open workspace" }),
    );
    expect(screen.getByRole("alert")).toHaveTextContent("246810");
    await user.clear(screen.getByLabelText("Six-digit demonstration code"));
    await user.type(
      screen.getByLabelText("Six-digit demonstration code"),
      "246810",
    );
    await user.click(
      screen.getByRole("button", { name: "Verify & open workspace" }),
    );
    expect(
      screen.getByRole("heading", { name: /Good morning/ }),
    ).toBeInTheDocument();
  });
  it("requires separate staff presence and completion confirmations", async () => {
    sessionStorage.setItem("sarathy-web-role", "School Administrator");
    const user = userEvent.setup();
    render(<App />);
    await user.click(screen.getByRole("button", { name: "View TRP-1042" }));
    let dialog = screen.getByRole("dialog");
    const start = within(dialog).getByRole("button", {
      name: /Simulate driver starting trip/,
    });
    expect(start).toBeDisabled();
    await user.click(
      within(dialog).getByRole("button", { name: /Driver presence/ }),
    );
    expect(start).toBeDisabled();
    await user.click(
      within(dialog).getByRole("button", { name: /Attendant presence/ }),
    );
    expect(start).toBeEnabled();
    await user.click(start);
    await user.click(
      within(dialog).getByRole("button", { name: /Driver End Trip/ }),
    );
    expect(
      within(dialog).getByText("Pending Completion", { exact: true }),
    ).toBeInTheDocument();
    expect(
      within(dialog).queryByText("Completed", { exact: true }),
    ).not.toBeInTheDocument();
    await user.click(
      within(dialog).getByRole("button", { name: /Attendant completion/ }),
    );
    expect(
      within(dialog).getByText("Completed", { exact: true }),
    ).toBeInTheDocument();
    expect(
      within(dialog).getByText(/Simulated location sharing has stopped/),
    ).toBeInTheDocument();
  });
  it("prevents operational approval for expired mandatory vehicle documents", async () => {
    sessionStorage.setItem("sarathy-web-role", "School Administrator");
    const user = userEvent.setup();
    render(<App />);
    await user.click(
      screen.getByRole("button", {
        name: "Vehicle document expired Bus 03 · Insurance Operational access blocked",
      }),
    );
    const dialog = screen.getByRole("dialog");
    expect(
      within(dialog).getByRole("button", { name: /Approve for operation/ }),
    ).toBeDisabled();
    expect(
      within(dialog).getByText("Insurance requires a valid verified record"),
    ).toBeInTheDocument();
  });
  it("retains the final active administrator", async () => {
    sessionStorage.setItem("sarathy-web-role", "School Administrator");
    const user = userEvent.setup();
    render(<App />);
    await user.click(screen.getByRole("button", { name: "School Settings" }));
    await user.click(screen.getByRole("button", { name: "Administrators" }));
    expect(screen.getByRole("button", { name: "Deactivate" })).toBeDisabled();
  });
  it("keeps school staff verification read-only for the platform role", async () => {
    sessionStorage.setItem("sarathy-web-role", "Platform Super Administrator");
    const user = userEvent.setup();
    render(<App />);
    await user.click(
      screen.getByRole("button", { name: /Driving licence renewal/ }),
    );
    const dialog = screen.getByRole("dialog");
    expect(
      within(dialog).queryByRole("button", { name: /Verify & activate/ }),
    ).not.toBeInTheDocument();
    expect(
      within(dialog).getByText(
        /Routine verification decisions are made by the school/,
      ),
    ).toBeInTheDocument();
  });
});
