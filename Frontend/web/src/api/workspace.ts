import { initialState, type State, type Route } from "../model";
import type { Workspace } from "./client";
const str = (v: unknown) => (v == null ? "" : String(v));
const roles: Record<string, string> = {
  fleetManager: "Fleet Manager",
  driver: "Driver",
  attendant: "Attendant",
  parent: "Parent",
  schoolAdmin: "School Administrator",
  superAdmin: "Platform Super Administrator",
};
const lifecycle: Record<string, string> = {
  scheduled: "Scheduled",
  ready: "Ready to Start",
  active: "Active",
  interrupted: "Interrupted",
  completionPending: "Pending Completion",
  completed: "Completed",
  cancelled: "Cancelled",
};
export function routeFromDto(r: any): Route {
  return {
    id: r.id,
    name: r.name,
    session: r.session ?? "School route",
    geometry: r.geometry,
    code: r.code,
    stops: (r.stops ?? []).map((s: any) => ({
      name: s.name,
      time: s.time,
      latitude: s.latitude,
      longitude: s.longitude,
      location: `${s.latitude}, ${s.longitude}`,
    })),
  };
}
export function schoolTime(value: string, timezone = "Asia/Kolkata") {
  const date = new Date(
    value.endsWith("Z") || /[+-]\d\d:\d\d$/.test(value) ? value : `${value}Z`,
  );
  if (!Number.isFinite(date.getTime())) return { date: "", time: "" };
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: timezone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(date);
  const p = (t: string) => parts.find((x) => x.type === t)?.value ?? "";
  return {
    date: `${p("year")}-${p("month")}-${p("day")}`,
    time: `${p("hour")}:${p("minute")}`,
  };
}
export function emptyConnectedState(): State {
  const blank = initialState();
  return {
    ...blank,
    schools: [
      {
        id: "",
        name: "Connecting…",
        city: "",
        contact: "",
        email: "",
        status: "Loading",
        onboarded: false,
        primary: "",
      },
    ],
    admins: [],
    staff: [],
    buses: [],
    routes: [],
    students: [],
    trips: [],
    notices: [],
    incidents: [],
    records: [],
    audit: [],
    config: {
      ...blank.config,
      schoolName: "Connecting…",
      email: "",
      phone: "",
      address: "",
      mandatoryDocs: [],
      channels: ["In-app"],
    },
  };
}
export function adaptWorkspace(w: Workspace): State {
  const defaults = emptyConnectedState();
  const config = w.config ?? {};
  const school = w.school ?? {};
  const guardians = w.guardians ?? [];
  const mandatoryDocs: string[] =
    school.mandatoryDocumentTypes ?? config.mandatoryDocumentTypes ?? [];
  const asOfDate = schoolTime(
    w.serverTime,
    school.timezone ?? "Asia/Kolkata",
  ).date;
  return {
    remote: {
      connected: true,
      revision: w.revision,
      serverTime: w.serverTime,
      workspace: w,
      user: w.currentUser,
    },
    schools: (w.schools?.length ? w.schools : [school]).map((s: any) => ({
      id: s.id,
      name: s.name,
      city: str(s.city),
      contact: str(s.contact),
      email: str(s.email),
      status: s.status ?? "Active",
      onboarded: !!s.onboarded,
      primary: str(s.contact),
      isDemo: !!s.isDemo,
    })),
    admins: (w.administrators ?? []).map((a: any) => ({
      ...a,
      invited: !a.contactVerified,
    })),
    staff: (w.staff ?? []).map((s: any) => ({
      ...s,
      asOfDate,
      role: roles[s.role] ?? s.role,
      expiry: str(s.licenceExpiry),
      document: str(s.identityDocument),
      licence: str(s.licence),
      reason: str(s.reason),
    })),
    buses: (w.vehicles ?? []).map((v: any) => ({
      id: v.id,
      asOfDate,
      reg: v.registration,
      model: str(v.model),
      manufacturer: str(v.manufacturer),
      capacity: Number(v.seats ?? 40),
      year: str(v.year),
      chassis: str(v.chassis),
      engine: str(v.engine),
      owner: str(v.ownership),
      driver: str(v.driverId),
      attendant: str(v.attendantId),
      status: v.approved && v.status === "Operational" ? "Approved" : v.status,
      photo: v.photo ? "Vehicle photograph recorded" : "",
      stage: v.stage ?? 1,
      odometer: v.odometer,
      docs: [
        ...(w.documents ?? [])
          .filter((d: any) => d.vehicleId === v.id && d.status !== "Superseded")
          .map((d: any) => ({
            id: d.id,
            type: d.name,
            number: str(d.number),
            issue: str(d.issueDate),
            expiry: str(d.expiry),
            file: d.downloadUrl ? `${d.name} · version ${d.version}` : "",
            downloadUrl: d.downloadUrl,
            status: d.status,
            version: d.version,
          })),
        // A saved draft may have no document records yet. Keep every missing
        // policy requirement available so registration can continue after reload.
        ...mandatoryDocs
          .filter(
            (type) =>
              !(w.documents ?? []).some(
                (d: any) =>
                  d.vehicleId === v.id &&
                  d.name === type &&
                  d.status !== "Superseded",
              ),
          )
          .map((type) => ({
            type,
            number: "",
            issue: "",
            expiry: "",
            file: "",
            status: "Not Uploaded",
          })),
      ],
    })),
    routes: (w.routes ?? []).map(routeFromDto),
    students: (w.children ?? []).map((c: any) => {
      const parents = guardians.filter((g: any) => g.childIds.includes(c.id));
      const p = parents[0];
      return {
        id: c.id,
        name: c.name,
        className: c.className,
        admission: c.admissionNumber,
        parent: p?.name ?? "Invitation required",
        email: p?.email ?? "",
        phone: p?.phone ?? "",
        guardianId: p?.id,
        contactVerified: p?.contactVerified,
        route: c.routeId,
        stop: c.stop,
        status: p?.approvedChildIds.includes(c.id)
          ? "Approved"
          : p?.contactVerified
            ? "Pending Approval"
            : "Invitation Sent",
        additionalParents: parents.slice(1).map((g: any) => ({
          id: g.id,
          name: g.name,
          email: g.email,
          approved: g.approvedChildIds.includes(c.id),
          contactVerified: g.contactVerified,
        })),
      };
    }),
    trips: (w.trips ?? []).map((t: any) => {
      const start = schoolTime(t.startTime, school.timezone),
        end = schoolTime(t.endTime, school.timezone);
      const track = (w.tracking ?? []).find((x: any) => x.tripId === t.id);
      return {
        id: t.id,
        title: t.title,
        route: t.routeId,
        bus: t.vehicleId,
        driver: t.driverId,
        attendant: t.attendantId,
        date: start.date,
        departure: start.time,
        arrival: end.time,
        status: lifecycle[t.status] ?? t.status,
        operational: t.operationalStatus ?? "On Schedule",
        driverConfirmed: !!t.driverConfirmed,
        attendantConfirmed: !!t.attendantConfirmed,
        driverEnded: !!t.driverCompletion,
        attendantEnded: !!t.attendantCompletion,
        connected: typeof track?.latitude === "number" && !track?.stale,
        recurring: t.recurring ? "Recurring" : "One-time",
        history: t.notes ?? [],
        routeSnapshot: t.routeSnapshot
          ? routeFromDto(t.routeSnapshot)
          : undefined,
      };
    }),
    notices: (w.announcements ?? []).map((n: any) => ({
      ...n,
      audience: n.routeId ?? "Whole school",
      history: (n.history ?? []).map((h: any) =>
        typeof h === "string" ? h : `${h.at} · ${h.after}`,
      ),
    })),
    incidents: (w.incidents ?? []).map((i: any) => ({
      id: i.id,
      category: i.type,
      bus: (w.trips ?? []).find((t: any) => t.id === i.tripId)?.vehicleId ?? "",
      trip: i.tripId,
      reporter: i.reporter,
      description: i.description,
      status: i.resolved ? "Resolved" : "Open",
      time: i.time,
      resolution: str(i.resolution),
      owner: str(i.owner),
      history: [],
    })),
    records: (w.maintenance ?? []).map((m: any) => ({
      id: m.id,
      type: m.type,
      bus: m.vehicleId,
      date: schoolTime(m.date, school.timezone).date,
      detail: m.description,
      odometer: Number(
        (w.vehicles ?? []).find((v: any) => v.id === m.vehicleId)?.odometer ??
          0,
      ),
      quantity: "",
      cost: str(m.cost),
      status: m.complete ? "Completed" : "Scheduled",
    })),
    audit: (w.audit ?? []).map((a: any, i: number) => ({
      id: `${a.time}-${i}`,
      actor: a.actor,
      action: a.action,
      record: str(a.recordId),
      detail: str(a.detail),
      time: a.time,
    })),
    config: {
      ...defaults.config,
      schoolName: school.name ?? "School",
      email: str(config.email),
      phone: str(config.phone),
      address: str(config.address),
      language: config.language ?? "English",
      units: config.units ?? "Kilometres",
      reminders: String(config.reminderDays ?? config.reminders ?? 30),
      pendingReminder: String(config.pendingReminder ?? 15),
      mandatoryDocs,
      channels: config.channels ?? ["In-app"],
    },
  };
}
