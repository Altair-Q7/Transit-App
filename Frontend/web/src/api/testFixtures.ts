import type { AuthSession, Workspace } from "./client";
export function session(role = "schoolAdmin"): AuthSession {
  return {
    accessToken: "access-one",
    refreshToken: "refresh-one",
    expiresIn: 900,
    user: {
      id: "admin-1",
      name: "Test School Administrator",
      email: "admin@stcarlos.demo",
      role,
      schoolId: "SCH-DEMO-001",
      schoolName: "St. Carlos Test School",
      isDemo: true,
    },
  };
}
export function workspace(): Workspace {
  return {
    currentUser: session().user,
    school: {
      id: "SCH-DEMO-001",
      name: "St. Carlos Test School",
      isDemo: true,
      timezone: "Asia/Kolkata",
      mandatoryDocumentTypes: ["Insurance"],
    },
    revision: 4,
    serverTime: "2026-12-03T14:00:00Z",
    schools: [
      {
        id: "SCH-DEMO-001",
        name: "St. Carlos Test School",
        status: "Active",
        onboarded: true,
        isDemo: true,
      },
    ],
    administrators: [
      {
        id: "admin-1",
        name: "Test School Administrator",
        email: "admin@stcarlos.demo",
        active: true,
        primary: true,
        contactVerified: true,
      },
    ],
    staff: [
      {
        id: "driver-real",
        name: "Real Driver",
        role: "driver",
        status: "Verified",
        email: "driver@stcarlos.demo",
        phone: "9000000011",
        licence: "DL-1",
        licenceExpiry: "2030-12-31",
        identityDocument: "ID-REF",
        contactVerified: true,
      },
      {
        id: "attendant-real",
        name: "Real Attendant",
        role: "attendant",
        status: "Verified",
        email: "attendant@stcarlos.demo",
        phone: "9000000012",
        identityDocument: "ID-REF",
        contactVerified: true,
      },
    ],
    guardians: [],
    children: [],
    vehicles: [
      {
        id: "vehicle-real",
        registration: "KL-07-TEST",
        manufacturer: "Tata",
        model: "School Bus",
        seats: 40,
        year: "2026",
        chassis: "CH-1",
        engine: "EN-1",
        ownership: "School owned",
        driverId: "driver-real",
        attendantId: "attendant-real",
        status: "Operational",
        approved: true,
        photo: "Seed photo",
        stage: 5,
        odometer: 1200,
      },
    ],
    documents: [
      {
        id: "doc-real",
        vehicleId: "vehicle-real",
        name: "Insurance",
        number: "INS-1",
        expiry: "2030-12-31",
        status: "Verified",
        downloadUrl: "/documents/doc-real/file",
        version: 1,
      },
    ],
    routes: [
      {
        id: "route-real",
        code: "R1",
        name: "Real Road",
        stops: [
          { name: "Stop A", time: "07:00", latitude: 10, longitude: 76.3 },
          { name: "Stop B", time: "07:30", latitude: 10.02, longitude: 76.35 },
        ],
      },
    ],
    trips: [
      {
        id: "trip-real",
        routeId: "route-real",
        vehicleId: "vehicle-real",
        driverId: "driver-real",
        attendantId: "attendant-real",
        title: "School journey",
        startTime: "2026-12-03T01:30:00Z",
        endTime: "2026-12-03T02:00:00Z",
        status: "scheduled",
        driverConfirmed: false,
        attendantConfirmed: false,
        driverCompletion: false,
        attendantCompletion: false,
        recurring: false,
        notes: [],
        locationMode: "gps",
      },
    ],
    incidents: [],
    announcements: [],
    maintenance: [],
    notifications: [],
    audit: [],
    tracking: [],
    config: {
      persistent: true,
      geoapifyConfigured: false,
      email: "school@stcarlos.demo",
      phone: "9000000010",
      address: "Test address",
      mandatoryDocumentTypes: ["Insurance"],
    },
  };
}
export function json(value: unknown, status = 200) {
  return new Response(JSON.stringify(value), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}
