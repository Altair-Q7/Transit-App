import type { SessionUser, Workspace } from "./api/client";
import scenario from "./demo-scenario.json";
export type Role = "School Administrator" | "Platform Super Administrator";
export type Staff = {
  asOfDate?: string;
  id: string;
  name: string;
  role: string;
  email: string;
  phone: string;
  status: string;
  licence: string;
  expiry: string;
  document: string;
  reason?: string;
};
export type Bus = {
  asOfDate?: string;
  manufacturer?: string;
  odometer?: number;
  id: string;
  reg: string;
  model: string;
  capacity: number;
  year: string;
  chassis: string;
  engine: string;
  owner: string;
  driver: string;
  attendant: string;
  status: string;
  docs: DocumentRecord[];
  photo: string;
  stage: number;
};
export type DocumentRecord = {
  id?: string;
  downloadUrl?: string;
  version?: number;
  type: string;
  number: string;
  issue: string;
  expiry: string;
  file: string;
  status: string;
};
export type Route = {
  geometry?: GeoJSON.Geometry;
  code?: string;
  id: string;
  name: string;
  session: string;
  stops: {
    name: string;
    time: string;
    location: string;
    latitude?: number;
    longitude?: number;
  }[];
};
export type Student = {
  guardianId?: string;
  contactVerified?: boolean;
  id: string;
  name: string;
  className: string;
  parent: string;
  email: string;
  phone: string;
  route: string;
  stop: string;
  status: string;
  admission?: string;
  additionalParents?: {
    id?: string;
    name: string;
    email: string;
    approved?: boolean;
    contactVerified?: boolean;
  }[];
};
export type Trip = {
  title?: string;
  id: string;
  route: string;
  bus: string;
  driver: string;
  attendant: string;
  date: string;
  departure: string;
  arrival: string;
  status: string;
  operational: string;
  driverConfirmed: boolean;
  attendantConfirmed: boolean;
  driverEnded: boolean;
  attendantEnded: boolean;
  connected: boolean;
  recurring: string;
  history: string[];
  routeSnapshot?: Route;
};
export type Notice = {
  id: string;
  title: string;
  message: string;
  audience: string;
  status: string;
  time: string;
  history: string[];
};
export type Incident = {
  id: string;
  category: string;
  bus: string;
  trip: string;
  reporter: string;
  description: string;
  status: string;
  time: string;
  resolution: string;
  owner: string;
  history: string[];
};
export type RecordEntry = {
  id: string;
  type: string;
  bus: string;
  date: string;
  detail: string;
  odometer: number;
  quantity: string;
  cost: string;
  status: string;
};
export type School = {
  isDemo?: boolean;
  id: string;
  name: string;
  city: string;
  contact: string;
  email: string;
  status: string;
  onboarded: boolean;
  primary: string;
};
export type Admin = {
  id: string;
  name: string;
  email: string;
  primary: boolean;
  active: boolean;
  invited?: boolean;
};
export type Audit = {
  id: string;
  actor: string;
  action: string;
  record: string;
  time: string;
  detail: string;
};
export type State = {
  remote?: {
    connected: true;
    revision: number;
    serverTime: string;
    workspace: Workspace;
    user: SessionUser;
  };
  schools: School[];
  admins: Admin[];
  staff: Staff[];
  buses: Bus[];
  routes: Route[];
  students: Student[];
  trips: Trip[];
  notices: Notice[];
  incidents: Incident[];
  records: RecordEntry[];
  audit: Audit[];
  config: {
    schoolName: string;
    email: string;
    phone: string;
    address: string;
    language: string;
    units: string;
    reminders: string;
    pendingReminder: string;
    mandatoryDocs: string[];
    channels: string[];
  };
};
export const DEMO_DATE = "2026-11-23";
export const DOC_TYPES = [
  "Registration certificate",
  "Motor insurance",
  "Fitness certificate",
  "Pollution certificate",
  "Permit",
  "Road tax receipt",
];
export function initialState(): State {
  const roleLabel = (role: string) =>
    ({
      driver: "Driver",
      attendant: "Attendant",
      fleetManager: "Fleet Manager",
    })[role] ?? role;
  const docs = (expired = false): DocumentRecord[] =>
    scenario.school.mandatoryDocumentTypes.map((type, i) => ({
      type,
      number: `DEMO-${i + 100}`,
      issue: "2026-01-01",
      expiry: expired && type === "Insurance" ? "2026-11-20" : "2027-06-30",
      file: `Fictional ${type}.pdf`,
      status: expired && type === "Insurance" ? "Expired" : "Verified",
    }));
  const staff: Staff[] = scenario.staff.map((s) => {
    const a = scenario.accounts.find((a) => a.id === s.id)!;
    return {
      id: s.id,
      name: s.name,
      role: roleLabel(s.role),
      email: a.email,
      phone: a.phone,
      status: s.status === "verified" ? "Verified" : "Suspended",
      licence:
        s.role === "driver"
          ? `KL-DEMO-${s.id}`
          : "Identity / employment record",
      expiry: ("licenceExpiry" in s ? s.licenceExpiry : "2027-12-31") ?? "",
      document: "Fictional verification document.pdf",
      reason: "restriction" in s ? s.restriction : undefined,
    };
  });
  const routes: Route[] = scenario.routes.map((r) => ({
    id: r.id,
    name: r.name,
    session: r.session === "morning" ? "Morning" : "Afternoon",
    stops: r.stops.map((s) => ({
      name: s.name,
      time: s.time,
      location: `Illustrative point ${s.x}, ${s.y}`,
    })),
  }));
  const students: Student[] = scenario.children.map((c) => {
    const p = scenario.accounts.find(
      (a) => a.id === c.parentIds[c.parentIds.length - 1],
    )!;
    return {
      id: c.id,
      admission: c.admissionNumber,
      name: c.name,
      className: c.className,
      parent: p.name,
      email: p.email,
      phone: p.phone,
      route: c.routeId,
      stop: scenario.routes
        .find((r) => r.id === c.routeId)!
        .stops.find((s) => s.id === c.stopId)!.name,
      status: "Approved",
      additionalParents: c.parentIds.slice(0, -1).map((id) => {
        const p = scenario.accounts.find((a) => a.id === id)!;
        return { name: p.name, email: p.email };
      }),
    };
  });
  const trips: Trip[] = scenario.trips.map((t) => ({
    id: t.id,
    route: t.routeId,
    bus: t.vehicleId,
    driver: t.driverId,
    attendant: t.attendantId,
    date: "date" in t ? (t.date ?? DEMO_DATE) : DEMO_DATE,
    departure: t.startTime,
    arrival: t.endTime,
    status:
      t.status === "active"
        ? "Active"
        : t.status === "completed"
          ? "Completed"
          : "Scheduled",
    operational: t.operationalStatus,
    driverConfirmed: t.driverConfirmed,
    attendantConfirmed: t.attendantConfirmed,
    driverEnded: t.driverCompletion,
    attendantEnded: t.attendantCompletion,
    connected: t.status === "active",
    recurring: "recurring" in t && t.recurring ? "Selected weekdays" : "Manual",
    history: [
      t.status === "active"
        ? "07:20 · Independent staff confirmations recorded; driver started trip; simulated location sharing began"
        : t.status === "completed"
          ? "22 Nov · Both independent completion confirmations recorded; simulated location sharing stopped"
          : "22 Nov · Scheduled by Dr. Meera Nair",
    ],
  }));
  trips.forEach((t) => {
    if (t.status === "Completed")
      t.routeSnapshot = structuredClone(routes.find((r) => r.id === t.route));
  });
  return {
    schools: [
      {
        id: scenario.school.id,
        name: scenario.school.name,
        city: "Kochi, Kerala",
        contact: "Dr. Meera Nair",
        email: "admin@stcarlos.demo",
        status: "Active",
        onboarded: true,
        primary: "Dr. Meera Nair",
      },
    ],
    admins: [
      {
        id: "admin-1",
        name: "Dr. Meera Nair",
        email: "admin@stcarlos.demo",
        primary: true,
        active: true,
      },
    ],
    staff,
    routes,
    students,
    trips,
    buses: scenario.vehicles.map((b) => ({
      id: b.id,
      reg: b.registration,
      model: b.model,
      capacity: b.capacity,
      year: "2024",
      chassis: `DEMO-CHASSIS-${b.id}`,
      engine: `DEMO-ENGINE-${b.id}`,
      owner: "School owned",
      driver: b.driverId,
      attendant: b.attendantId,
      status: b.approved ? "Approved" : "Blocked",
      docs: docs(!b.approved),
      photo: "school-buses.png",
      stage: 5,
    })),
    notices: [
      {
        id: "ANN-001",
        title: scenario.announcements[0].title,
        message: scenario.announcements[0].message,
        audience: "All approved parents",
        status: "Published",
        time: "23 Nov 2026, 06:45",
        history: [
          "23 Nov · Published by Dr. Meera Nair; local parent notification recorded",
        ],
      },
    ],
    incidents: [
      {
        id: "INC-001",
        category: "Traffic congestion",
        bus: "bus-2",
        trip: "TRP-1043",
        reporter: "Suresh Pillai",
        description:
          "Traffic near Palarivattom junction. Estimated additional delay: 10 minutes.",
        status: "Open",
        time: "23 Nov 2026, 07:32",
        resolution: "",
        owner: "Arun Thomas",
        history: [
          "07:32 · Reported by Suresh Pillai while safely stopped",
          "07:32 · Local notice recorded for relevant approved parents",
        ],
      },
    ],
    records: [
      {
        id: "REC-001",
        type: "Service",
        bus: "bus-2",
        date: "2026-11-25",
        detail: "Scheduled servicing and brake inspection",
        odometer: 36720,
        quantity: "",
        cost: "",
        status: "Scheduled",
      },
      {
        id: "REC-002",
        type: "Fuel",
        bus: "bus-1",
        date: "2026-11-22",
        detail: "Diesel refill · manually recorded",
        odometer: 42850,
        quantity: "42",
        cost: "3990",
        status: "Recorded",
      },
      {
        id: "REC-003",
        type: "Inspection",
        bus: "bus-3",
        date: "2026-11-23",
        detail:
          "Tyres, lights, brakes and safety equipment checked. Insurance restriction retained.",
        odometer: 51240,
        quantity: "",
        cost: "",
        status: "Passed",
      },
    ],
    audit: [
      {
        id: "AUD-001",
        actor: "Demo compliance check",
        action: "Driver operational access suspended",
        record: "driver-3",
        time: "21 Nov 2026, 00:00",
        detail:
          "Driving licence expired · renewal requires school verification",
      },
      {
        id: "AUD-002",
        actor: "Demo compliance check",
        action: "Vehicle blocked",
        record: "bus-3",
        time: "21 Nov 2026, 00:00",
        detail: "Insurance expired · Approved → Blocked",
      },
      {
        id: "AUD-003",
        actor: "Dr. Meera Nair",
        action: "Announcement published",
        record: "ANN-001",
        time: "23 Nov 2026, 06:45",
        detail: "Examination week transport timings · approved parent audience",
      },
    ],
    config: {
      schoolName: scenario.school.name,
      email: scenario.school.email,
      phone: scenario.school.phone,
      address: scenario.school.address + " · Fictional demonstration school",
      language: "English",
      units: "Kilometres",
      reminders: "30, 15, 7",
      pendingReminder: "30",
      mandatoryDocs: [...scenario.school.mandatoryDocumentTypes],
      channels: ["In-app", "Email"],
    },
  };
}
export function staffEligible(s: Staff | undefined) {
  return (
    !!s &&
    s.status === "Verified" &&
    (s.role !== "Driver" || s.expiry >= (s.asOfDate??DEMO_DATE))
  );
}
export function vehicleIssues(bus: Bus, mandatory: string[]) {
  return mandatory
    .filter(
      (type) =>
        !bus.docs.some(
          (d) =>
            d.type === type && d.status === "Verified" && d.expiry >= (bus.asOfDate??DEMO_DATE),
        ),
    )
    .map((type) => `${type} requires a valid verified record`);
}
export function tripIssues(
  trip: Trip,
  state: State,
  checkActive = false,
): string[] {
  const issues: string[] = [];
  const bus = state.buses.find((x) => x.id === trip.bus);
  if (
    !bus ||
    bus.status !== "Approved" ||
    vehicleIssues(bus, state.config.mandatoryDocs).length
  )
    issues.push(
      "Vehicle is not operationally approved or has invalid documents.",
    );
  if (!staffEligible(state.staff.find((x) => x.id === trip.driver)))
    issues.push("Driver is not eligible or licence has expired.");
  if (!staffEligible(state.staff.find((x) => x.id === trip.attendant)))
    issues.push("Attendant is not verified and eligible.");
  if (trip.arrival <= trip.departure)
    issues.push("Expected arrival must be after departure.");
  for (const other of state.trips) {
    if (
      other.id === trip.id ||
      other.status === "Cancelled" ||
      other.status === "Completed"
    )
      continue;
    const overlap =
      trip.date === other.date &&
      trip.departure < other.arrival &&
      other.departure < trip.arrival;
    const active =
      checkActive &&
      ["Active", "Interrupted", "Pending Completion"].includes(other.status);
    if (overlap || active) {
      if (other.bus === trip.bus)
        issues.push(`Vehicle conflicts with ${other.id}.`);
      if (other.driver === trip.driver)
        issues.push(`Driver conflicts with ${other.id}.`);
      if (other.attendant === trip.attendant)
        issues.push(`Attendant conflicts with ${other.id}.`);
    }
  }
  return [...new Set(issues)];
}
export function recordAudit(
  state: State,
  actor: string,
  action: string,
  record: string,
  detail: string,
) {
  state.audit.unshift({
    id: `AUD-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
    actor,
    action,
    record,
    detail,
    time: new Date().toLocaleString("en-IN", {
      dateStyle: "medium",
      timeStyle: "short",
    }),
  });
}
export function csvCell(value: unknown) {
  return `"${(/^[=+@\-\t\r]/.test(String(value ?? "")) ? "'" + String(value ?? "") : String(value ?? "")).replace(/"/g, '""')}"`;
}

export function generateTripOccurrences(
  trip: Trip & { weekdays?: number[]; endDate?: string },
  state: State,
): Trip[] {
  if (trip.recurring !== "Selected weekdays") {
    const issues = tripIssues(trip, state);
    if (issues.length) throw new Error(issues.join(" "));
    return [trip];
  }
  if (!trip.weekdays?.length) throw new Error("Select at least one weekday.");
  if (!trip.endDate || trip.endDate < trip.date)
    throw new Error("Select a valid recurrence end date.");
  const days = (Date.parse(trip.endDate) - Date.parse(trip.date)) / 86400000;
  if (days > 90)
    throw new Error(
      "Use a recurrence date range of 90 days or fewer in this demo.",
    );
  const generated: Trip[] = [];
  for (
    let cursor = new Date(trip.date + "T12:00:00Z");
    cursor.toISOString().slice(0, 10) <= trip.endDate;
    cursor.setUTCDate(cursor.getUTCDate() + 1)
  ) {
    if (!trip.weekdays.includes(cursor.getUTCDay())) continue;
    const date = cursor.toISOString().slice(0, 10);
    const occurrence = {
      ...structuredClone(trip),
      date,
      id: generated.length === 0 ? trip.id : `${trip.id}-${date}`,
    };
    const issues = tripIssues(occurrence, {
      ...state,
      trips: [...state.trips, ...generated],
    });
    if (issues.length) throw new Error(`${date}: ${issues.join(" ")}`);
    generated.push(occurrence);
  }
  if (!generated.length)
    throw new Error("No selected weekdays occur in this date range.");
  return generated;
}
