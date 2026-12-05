import { describe, it, expect } from "vitest";
import {
  initialState,
  tripIssues,
  vehicleIssues,
  staffEligible,
  generateTripOccurrences,
  csvCell,
} from "./model";

describe("school operational safeguards", () => {
  it("uses one fictional organisation, three buses and consistent relationship data", () => {
    const state = initialState();
    expect(state.schools).toHaveLength(1);
    expect(state.buses).toHaveLength(3);
    expect(state.students).toHaveLength(3);
    expect(state.staff.filter((s) => s.role === "Driver")).toHaveLength(3);
    expect(state.students[1].additionalParents?.[0].name).toBe("James Joseph");
  });
  it("rejects an expired driver and mandatory vehicle document", () => {
    const state = initialState();
    expect(staffEligible(state.staff.find((s) => s.id === "driver-3"))).toBe(
      false,
    );
    expect(vehicleIssues(state.buses[2], state.config.mandatoryDocs)).toEqual([
      "Insurance requires a valid verified record",
    ]);
    expect(
      tripIssues(
        state.trips.find((t) => t.id === "TRP-1045")!,
        state,
      ),
    ).toEqual(
      expect.arrayContaining([
        expect.stringContaining("Driver is not eligible"),
        expect.stringContaining("Vehicle is not operationally approved"),
      ]),
    );
  });
  it("detects overlapping staff and bus assignments but allows adjacent journeys", () => {
    const state = initialState();
    const trip = {
      ...state.trips[0],
      id: "new-trip",
      departure: "07:45",
      arrival: "08:30",
    };
    expect(
      tripIssues(trip, state).filter((s) => s.includes("conflicts")),
    ).toHaveLength(3);
    trip.departure = "08:15";
    trip.arrival = "09:00";
    expect(tripIssues(trip, state)).toEqual([]);
  });
  it("blocks staff or vehicle starting a second trip while completion is pending", () => {
    const state = initialState();
    state.trips[0].status = "Pending Completion";
    const trip = {
      ...state.trips[0],
      id: "new-trip",
      departure: "10:00",
      arrival: "11:00",
    };
    expect(tripIssues(trip, state, true)).toEqual(
      expect.arrayContaining([
        expect.stringContaining("Driver conflicts"),
        expect.stringContaining("Attendant conflicts"),
      ]),
    );
  });
  it("generates only selected weekdays and validates every occurrence without partial results", () => {
    const state = initialState();
    state.trips = [];
    const trip = {
      ...initialState().trips[0],
      id: "repeat",
      recurring: "Selected weekdays",
      date: "2026-11-23",
      endDate: "2026-11-27",
      weekdays: [2, 4],
    };
    const generated = generateTripOccurrences(trip, state);
    expect(generated.map((t) => t.date)).toEqual(["2026-11-24", "2026-11-26"]);
    state.trips = [{ ...generated[1], id: "existing" }];
    expect(() => generateTripOccurrences(trip, state)).toThrow("2026-11-26");
    expect(state.trips).toHaveLength(1);
  });
  it("keeps completed route history independent from later route edits", () => {
    const state = initialState();
    const completed = state.trips.find((t) => t.status === "Completed")!;
    const oldName = completed.routeSnapshot!.name;
    const oldStop = completed.routeSnapshot!.stops[0].name;
    state.routes[0].name = "Revised route";
    state.routes[0].stops[0].name = "New stop";
    expect(completed.routeSnapshot!.name).toBe(oldName);
    expect(completed.routeSnapshot!.stops[0].name).toBe(oldStop);
  });
  it("quotes CSV content and neutralizes spreadsheet formulas", () => {
    expect(csvCell("=SUM(A1:A3)")).toBe('"\'=SUM(A1:A3)"');
    expect(csvCell('James, "Joe"')).toBe('"James, ""Joe"""');
    expect(csvCell("@command")).toBe('"\'@command"');
  });
});
