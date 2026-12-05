// @vitest-environment jsdom
import { describe, expect, it, vi } from "vitest";
import { adaptWorkspace } from "./workspace";
import { saveChange, coordinates } from "./commands";
import { ApiClient } from "./client";
import { workspace } from "./testFixtures";
describe("connected school workflows", () => {
  it("adapts scoped server records without repopulating fictional children or map coordinates", () => {
    const w = workspace();
    const state = adaptWorkspace(w);
    expect(state.students).toEqual([]);
    expect(state.buses[0].reg).toBe("KL-07-TEST");
    expect(state.trips[0]).toMatchObject({
      date: "2026-12-03",
      departure: "07:00",
      arrival: "07:30",
      status: "Scheduled",
      connected: false,
    });
    expect(state.routes[0].stops[0].location).toBe("10, 76.3");
    expect(state.routes[0].geometry).toBeUndefined();
  });
  it("sends an explicit announcement command and returns only the server snapshot", async () => {
    const before = adaptWorkspace(workspace()),
      after = structuredClone(before);
    after.notices.push({
      id: "browser-temporary-id",
      title: "Traffic update",
      message: "Use the west gate.",
      audience: "Whole school",
      status: "Draft",
      time: "local",
      history: [],
    });
    const saved = {
      ...workspace(),
      revision: 5,
      announcements: [
        {
          id: "server-id",
          title: "Traffic update",
          message: "Use the west gate.",
          status: "Draft",
          time: "server",
          history: [],
        },
      ],
    };
    const command = vi.fn().mockResolvedValue({
      workspace: saved,
      result: { id: "server-id" },
      revision: 5,
    });
    const api = { command } as unknown as ApiClient;
    expect(
      await saveChange(
        api,
        before,
        after,
        "Created notice",
        "browser-temporary-id",
        "",
      ),
    ).toBe(saved);
    expect(command).toHaveBeenCalledWith(
      "announcement.save",
      {
        title: "Traffic update",
        message: "Use the west gate.",
        status: "Draft",
      },
      4,
    );
    expect(before.notices).toEqual([]);
  });
  it("sends the boolean photo contract when saving an incomplete vehicle draft", async () => {
    const data = workspace();
    data.vehicles[0].photo = false;
    const before = adaptWorkspace(data),
      after = structuredClone(before);
    expect(before.buses[0].photo).toBe("");
    after.buses[0].reg = "DRAFT-REG";
    after.buses[0].status = "Draft";
    const command = vi
      .fn()
      .mockResolvedValue({ workspace: data, result: { id: "vehicle-real" } });
    await saveChange(
      { command } as unknown as ApiClient,
      before,
      after,
      "Saved vehicle draft",
      "vehicle-real",
      "",
    );
    expect(command).toHaveBeenCalledWith(
      "vehicle.draft",
      expect.objectContaining({ photo: false, submit: false }),
      4,
    );
    after.buses[0].photo = "data:image/png;base64,selected-image";
    await saveChange(
      { command } as unknown as ApiClient,
      before,
      after,
      "Saved vehicle draft",
      "vehicle-real",
      "",
    );
    expect(command).toHaveBeenLastCalledWith(
      "vehicle.draft",
      expect.objectContaining({ photo: true }),
      4,
    );
  });
  it("prevents school administrators from impersonating a crew confirmation", async () => {
    const before = adaptWorkspace(workspace()),
      after = structuredClone(before);
    after.trips[0].driverConfirmed = true;
    const command = vi.fn();
    await expect(
      saveChange(
        { command } as unknown as ApiClient,
        before,
        after,
        "Driver presence confirmed (simulated)",
        "trip-real",
        "",
      ),
    ).rejects.toThrow(/independently/);
    expect(command).not.toHaveBeenCalled();
  });
  it("retains the acknowledged snapshot when a concurrent edit is rejected", async () => {
    const before = adaptWorkspace(workspace()),
      after = structuredClone(before);
    after.routes[0].name = "Changed";
    const command = vi
      .fn()
      .mockRejectedValue(new Error("School data changed. Refresh and review."));
    await expect(
      saveChange(
        { command } as unknown as ApiClient,
        before,
        after,
        "Updated route",
        "route-real",
        "",
      ),
    ).rejects.toThrow(/School data changed/);
    expect(before.routes[0].name).toBe("Real Road");
  });
  it("rejects place names without a selected real map coordinate before sending a route", async () => {
    expect(() => coordinates("Near the school")).toThrow(/real map position/);
    const before = adaptWorkspace(workspace()),
      after = structuredClone(before);
    after.routes[0].stops[0].location = "Near the school";
    const command = vi.fn();
    await expect(
      saveChange(
        { command } as unknown as ApiClient,
        before,
        after,
        "Updated route",
        "route-real",
        "",
      ),
    ).rejects.toThrow(/map position/);
    expect(command).not.toHaveBeenCalled();
  });
  it("selects the newly designated primary administrator instead of the previous primary", async () => {
    const before = adaptWorkspace(workspace());
    before.admins.push({
      id: "admin-2",
      name: "Second admin",
      email: "second@test",
      primary: false,
      active: true,
    });
    const after = structuredClone(before);
    after.admins.forEach((a) => (a.primary = a.id === "admin-2"));
    const command = vi
      .fn()
      .mockResolvedValue({ workspace: workspace(), result: {} });
    await saveChange(
      { command } as unknown as ApiClient,
      before,
      after,
      "Primary administrator designated",
      "admin-2",
      "",
    );
    expect(command).toHaveBeenCalledWith(
      "administrator.primary",
      { id: "admin-2" },
      4,
    );
  });
});
