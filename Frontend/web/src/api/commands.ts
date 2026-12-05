import type { State } from "../model";
import { ApiClient, pendingFiles, type Workspace } from "./client";
const changed = <T extends { id: string }>(before: T[], after: T[]) =>
  after.filter(
    (a) =>
      JSON.stringify(a) !== JSON.stringify(before.find((b) => b.id === a.id)),
  );
const existingId = (rows: { id: string }[], id: string) =>
  rows.some((r) => r.id === id) ? { id } : {};
const canonical: Record<string, string> = {
  Driver: "driver",
  Attendant: "attendant",
  "Fleet Manager": "fleetManager",
};
export function coordinates(location: string) {
  const values = location.split(",").map((x) => Number(x.trim()));
  if (
    values.length !== 2 ||
    values.some((x) => !Number.isFinite(x)) ||
    Math.abs(values[0]) > 90 ||
    Math.abs(values[1]) > 180
  )
    throw new Error(
      "Select a real map position for each stop (latitude, longitude).",
    );
  return { latitude: values[0], longitude: values[1] };
}
/** Translate each UI workflow into an explicit server action. The server remains authoritative. */
export async function saveChange(
  api: ApiClient,
  before: State,
  after: State,
  action: string,
  record: string,
  detail: string,
): Promise<Workspace> {
  let workspace = before.remote!.workspace;
  let acknowledged = 0;
  const send = async (name: string, payload: Record<string, unknown>) => {
    const response = await api.command(name, payload, workspace.revision);
    workspace = response.workspace;
    acknowledged++;
    return response.result;
  };
  if (
    /\(simulated\)|GPS connection|invitation accepted/i.test(action) &&
    !(
      /School onboarding/.test(action) &&
      after.schools.find((s) => s.id === record)?.isDemo
    )
  )
    throw new Error(
      "Crew confirmations and contact activation must be completed independently in the account holder’s app.",
    );
  const staff = changed(before.staff, after.staff)[0];
  const child = changed(before.students, after.students)[0];
  const bus = changed(before.buses, after.buses)[0];
  const route = changed(before.routes, after.routes)[0];
  const trips = changed(before.trips, after.trips);
  const notice = changed(before.notices, after.notices)[0];
  const incident = changed(before.incidents, after.incidents)[0];
  const maintenance = changed(before.records, after.records)[0];
  const admin = changed(before.admins, after.admins)[0];
  const school = changed(before.schools, after.schools)[0];
  try {
    if (action === "School profile updated")
      await send("school.profile", {
        name: after.config.schoolName,
        email: after.config.email,
        phone: after.config.phone,
        address: after.config.address,
      });
    else if (action === "School preferences updated") {
      if (
        JSON.stringify(before.config.mandatoryDocs) !==
        JSON.stringify(after.config.mandatoryDocs)
      )
        await send("school.documentPolicy", {
          mandatoryDocumentTypes: after.config.mandatoryDocs,
        });
      else
        await send("school.preferences", {
          language: after.config.language,
          units: after.config.units,
          reminderDays: after.config.reminders
            .split(",")
            .map((x) => Number(x.trim()))
            .filter(Number.isFinite),
          pendingReminder: Number(after.config.pendingReminder),
          channels: after.config.channels,
        });
    } else if (/mandatory|document checklist|document policy/i.test(action))
      await send("school.documentPolicy", {
        mandatoryDocumentTypes: after.config.mandatoryDocs,
      });
    else if (staff) {
      if (!before.staff.some((s) => s.id === staff.id)) {
        const invited = await send("staff.invite", {
          name: staff.name,
          email: staff.email,
          phone: staff.phone,
          staffRole: canonical[staff.role],
        });
        if (staff.document)
          await send("staff.submit", {
            id: invited.id,
            identity: staff.document,
            ...(staff.role === "Driver"
              ? { licence: staff.licence, expiry: staff.expiry }
              : {}),
          });
      } else if (/review started/i.test(action))
        await send("staff.beginReview", { id: staff.id });
      else if (staff.status === "Suspended")
        await send("staff.suspend", {
          id: staff.id,
          reason: staff.reason || detail,
        });
      else if (
        ["Verified", "Rejected"].includes(staff.status) &&
        !/Updated staff/.test(action)
      )
        await send("staff.review", {
          id: staff.id,
          approve: staff.status === "Verified",
          reason: staff.reason || detail,
        });
      else
        await send("staff.submit", {
          id: staff.id,
          identity: staff.document,
          ...(staff.role === "Driver"
            ? { licence: staff.licence, expiry: staff.expiry }
            : {}),
        });
    } else if (child) {
      const old = before.students.find((c) => c.id === child.id);
      if (/relationship|parent.*approved|parent.*revoked/i.test(action)) {
        const secondary = child.additionalParents?.find(
          (g) =>
            g.approved !==
            old?.additionalParents?.find((p) => p.id === g.id)?.approved,
        );
        const guardian = (workspace.guardians ?? []).find((g: any) =>
          secondary
            ? g.id === secondary.id
            : g.id === child.guardianId || g.email === child.email,
        );
        if (!guardian)
          throw new Error(
            "Invite and activate the guardian’s account before approving this relationship.",
          );
        await send("guardian.link", {
          guardianId: guardian.id,
          childId: child.id,
          approved: secondary
            ? !!secondary.approved
            : child.status === "Approved",
        });
      } else {
        const result = await send("student.save", {
          ...existingId(before.students, child.id),
          name: child.name,
          className: child.className,
          admission: child.admission || child.id,
          routeId: child.route,
          stop: child.stop,
        });
        const childId = result.id;
        if (!old || old.email !== child.email) {
          const guardian = (workspace.guardians ?? []).find(
            (g: any) => g.email.toLowerCase() === child.email.toLowerCase(),
          );
          if (guardian)
            await send("guardian.link", {
              guardianId: guardian.id,
              childId,
              approved: false,
            });
          else if (child.email)
            await send("guardian.invite", {
              name: child.parent,
              email: child.email,
              phone: child.phone,
              childId,
            });
        }
      }
    } else if (bus) {
      const old = before.buses.find((b) => b.id === bus.id);
      if (
        /document.*verified|document.*rejected|document review/i.test(action)
      ) {
        const doc = bus.docs.find(
          (d) =>
            JSON.stringify(d) !==
            JSON.stringify(old?.docs.find((p) => p.id === d.id)),
        );
        if (!doc?.id)
          throw new Error("Upload the document before reviewing it.");
        await send("vehicle.document.review", {
          id: doc.id,
          approve: doc.status === "Verified",
          reason: detail || "School document review",
        });
      } else if (/approv/i.test(action) && bus.status === "Approved")
        await send("vehicle.approve", { id: bus.id });
      else {
        const result = await send("vehicle.draft", {
          ...existingId(before.buses, bus.id),
          registration: bus.reg,
          manufacturer: bus.manufacturer || bus.model.split(" ")[0],
          model: bus.model,
          year: bus.year,
          capacity: bus.capacity,
          chassis: bus.chassis,
          engine: bus.engine,
          ownership: bus.owner,
          driverId: bus.driver,
          attendantId: bus.attendant,
          photo: !!bus.photo,
          stage: bus.stage,
          submit: bus.status !== "Draft",
        });
        for (const doc of bus.docs) {
          const file = pendingFiles.get(doc.file);
          if (file) {
            const document = await send("vehicle.document.submit", {
              vehicleId: result.id,
              type: doc.type,
              number: doc.number,
              expiry: doc.expiry,
              demoAsset: false,
            });
            workspace = await api.uploadDocument(document.id, file);
            pendingFiles.delete(doc.file);
          } else if (doc.file.startsWith("upload:"))
            throw new Error(
              "Please select this document again; its upload is no longer available in this tab.",
            );
        }
      }
    } else if (route)
      await send("route.save", {
        ...existingId(before.routes, route.id),
        name: route.name,
        ...(route.code ? { code: route.code } : {}),
        stops: route.stops.map((s) => ({
          name: s.name,
          time: s.time,
          ...coordinates(s.location),
        })),
      });
    else if (trips.length) {
      if (/Created trip|Updated trip/.test(action)) {
        if (trips.length > 1) {
          const ordered = [...trips].sort((a, b) =>
            a.date.localeCompare(b.date),
          );
          const t = ordered[0];
          const weekdays = [
            ...new Set(
              ordered.map((t) => {
                const day = new Date(`${t.date}T12:00:00Z`).getUTCDay();
                return day === 0 ? 7 : day;
              }),
            ),
          ];
          await send("trip.recurring", {
            routeId: t.route,
            vehicleId: t.bus,
            driverId: t.driver,
            attendantId: t.attendant,
            title:
              t.title ||
              after.routes.find((r) => r.id === t.route)?.name ||
              "School journey",
            startTime: `${t.date}T${t.departure}:00`,
            endTime: `${t.date}T${t.arrival}:00`,
            recurring: true,
            until: ordered[ordered.length - 1].date,
            weekdays,
          });
        } else {
          const t = trips[0];
          await send("trip.save", {
            ...(before.trips.some((p) => p.id === t.id)
              ? { editingId: t.id }
              : {}),
            routeId: t.route,
            vehicleId: t.bus,
            driverId: t.driver,
            attendantId: t.attendant,
            title:
              t.title ||
              after.routes.find((r) => r.id === t.route)?.name ||
              "School journey",
            startTime: `${t.date}T${t.departure}:00`,
            endTime: `${t.date}T${t.arrival}:00`,
            recurring: t.recurring === "Selected weekdays",
          });
        }
      } else {
        const t = trips[0];
        const actions: Record<string, string> = {
          "Trip cancelled": "trip.cancel",
          "Trip interrupted": "trip.interrupt",
          "Trip resumed": "trip.resume",
          "Pending completion resolved by administrator": "trip.resolve",
        };
        const name = actions[action];
        if (!name)
          throw new Error(
            "This action belongs to the independently authenticated crew member.",
          );
        await send(name, { id: t.id, reason: detail });
      }
    } else if (notice)
      await send(
        /withdraw/i.test(action)
          ? "announcement.withdraw"
          : "announcement.save",
        {
          ...existingId(before.notices, notice.id),
          title: notice.title,
          message: notice.message,
          status: notice.status,
          ...(after.routes.some((r) => r.id === notice.audience)
            ? { routeId: notice.audience }
            : {}),
        },
      );
    else if (incident) {
      if (/resolved/i.test(action))
        await send("incident.resolve", {
          id: incident.id,
          resolution: incident.resolution,
        });
      else if (before.incidents.some((i) => i.id === incident.id))
        throw new Error(
          "Incident reports are retained as submitted. Record a resolution or a new report instead.",
        );
      else
        await send("incident.report", {
          tripId: incident.trip,
          type: incident.category,
          description: incident.description,
          notifyParents: true,
        });
    } else if (maintenance) {
      const commands: Record<string, string> = {
        Fuel: "fuel.record",
        Odometer: "odometer.record",
        Inspection: "inspection.record",
      };
      await send(
        /completed/i.test(action)
          ? "maintenance.complete"
          : (commands[maintenance.type] ?? "maintenance.save"),
        /completed/i.test(action)
          ? { id: maintenance.id }
          : {
              vehicleId: maintenance.bus,
              title: maintenance.type,
              date: `${maintenance.date}T00:00:00`,
              type: maintenance.type,
              description: maintenance.detail,
              cost: Number(maintenance.cost || 0),
              reading: maintenance.odometer,
              ...(maintenance.type === "Fuel"
                ? { litres: Number(maintenance.quantity) }
                : {}),
              ...(maintenance.type === "Inspection"
                ? { passed: maintenance.status !== "Failed" }
                : {}),
            },
      );
    } else if (admin) {
      if (!before.admins.some((a) => a.id === admin.id))
        await send("administrator.invite", {
          name: admin.name,
          email: admin.email,
          phone: "",
        });
      else if (/primary/i.test(action))
        await send("administrator.primary", {
          id: after.admins.find((a) => a.primary)!.id,
        });
      else
        await send("administrator.activate", {
          id: admin.id,
          active: admin.active,
        });
    } else if (school) {
      if (!before.schools.some((s) => s.id === school.id))
        await send("school.invite", {
          name: school.name,
          city: school.city,
          contact: school.contact,
          email: school.email,
        });
      else if (/onboarding/i.test(action))
        await send("school.onboarding", { id: school.id });
      else if (/suspend|reactivat/i.test(action))
        await send("school.suspend", {
          id: school.id,
          active: school.status !== "Suspended",
          reason: detail,
        });
      else if (/activat/i.test(action))
        await send("school.activate", { id: school.id });
      else
        throw new Error(
          "This school record is managed through its onboarding and access controls.",
        );
    } else
      throw new Error(
        `“${action}” is not supported by the connected server. Nothing was changed.`,
      );
    return workspace;
  } catch (error) {
    if (acknowledged)
      throw new Error(
        `Some steps were saved to Sarathy. ${(error as Error).message} Review the refreshed records before retrying.`,
      );
    throw error;
  }
}
