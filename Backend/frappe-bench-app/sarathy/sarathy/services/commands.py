"""Transactional, allowlisted school workflows. Clients never replace workspaces."""

from datetime import timedelta, timezone
from zoneinfo import ZoneInfo
from pathlib import Path
import hashlib, secrets, re, math
import frappe
from .files import attach
from .store import *
from . import identity

RESOURCES = Path(__file__).resolve().parents[1] / "resources"


def new_user(actor, p, role):
    email = text(p, "email").casefold()
    phone = identity._phone(p.get("phone", ""))
    if not re.fullmatch(r"[^\s@]+@[^\s@]+\.[^\s@]+", email):
        fail(422, "Enter a valid email address.")
    if phone and not 10 <= len(phone) <= 15:
        fail(422, "Enter a valid phone number.")
    if frappe.db.exists("User", email) or (
        phone and frappe.db.exists("User", {"mobile_no": phone})
    ):
        fail(
            409,
            "This contact already has an account. Link its existing school relationship.",
        )
    if not actor.is_demo:
        identity._mail_ready()
    id = uid("user-")
    u = frappe.get_doc(
        {
            "doctype": "User",
            "email": email,
            "first_name": text(p, "name"),
            "mobile_no": phone,
            "user_type": "Website User",
            "enabled": 1,
            "send_welcome_email": 0,
            "custom_sarathy_id": id,
            "custom_sarathy_demo": int(actor.is_demo),
            "custom_sarathy_contact_verified": 0,
        }
    )
    u.insert(ignore_permissions=True)
    primary = role == "schoolAdmin" and not frappe.db.exists(
        "Sarathy User Membership", {"school": actor.school_id, "role": role}
    )
    m = insert(
        "User Membership",
        school=actor.school_id,
        user=u.name,
        role=role,
        active=int(role != "schoolAdmin"),
        is_primary=int(primary),
    )
    raw = secrets.token_urlsafe(32)
    expires = now() + timedelta(hours=48)
    insert(
        "Invitation",
        school=actor.school_id,
        user=u.name,
        membership=m.name,
        token_hash=identity._digest(raw),
        expires_at=expires,
        accepted=0,
        created_by=actor.user_id,
    )
    if not actor.is_demo:
        import html

        frappe.sendmail(
            recipients=[u.name],
            subject="Your invitation to Sarathy",
            message="Your invitation reference is "
            + html.escape(raw)
            + ". Use the invited contact. It expires in 48 hours.",
            delayed=True,
        )
    return u, {
        "accountId": id,
        "email": email,
        "code": raw if actor.is_demo else "",
        "expiresAt": iso(expires),
        "accepted": False,
    }


def trip_candidate(actor, p, id=None):
    s = school(actor)
    start = dt(p.get("startTime"), s.timezone)
    end = dt(p.get("endTime"), s.timezone)
    if end <= start:
        fail(422, "Arrival must follow departure.")
    return frappe.get_doc(
        {
            "doctype": "Sarathy Trip",
            "name": id or uid("TRP-"),
            "school": actor.school_id,
            "route": text(p, "routeId"),
            "vehicle": text(p, "vehicleId"),
            "driver": user_id(text(p, "driverId"), actor.school_id, "driver"),
            "attendant": user_id(text(p, "attendantId"), actor.school_id, "attendant"),
            "title": text(p, "title", "School journey"),
            "start_time": start,
            "end_time": end,
            "status": "scheduled",
            "driver_confirmed": 0,
            "attendant_confirmed": 0,
            "driver_completed": 0,
            "attendant_completed": 0,
            "location_mode": "gps",
            "recurring": int(bool(p.get("recurring"))),
            "notes_json": "[]",
            "operational_status": "On schedule",
            "delay_minutes": 0,
        }
    )


def trips(actor, n, p):
    if n in {"trip.save", "trip.recurring"}:
        require(actor, "schoolAdmin", "fleetManager")
        operational(actor)
        clean(
            p,
            "id",
            "editingId",
            "routeId",
            "vehicleId",
            "driverId",
            "attendantId",
            "title",
            "startTime",
            "endTime",
            "recurring",
            "until",
            "weekdays",
        )
        old = scoped("Trip", p["editingId"], actor) if p.get("editingId") else None
        if old and old.status not in {"scheduled", "ready"}:
            fail(409, "Only an unstarted trip may be rescheduled.")
        candidate = trip_candidate(actor, p, old.name if old else None)
        candidates = [candidate]
        if n == "trip.recurring":
            if old:
                fail(422, "Edit individual recurring trips separately.")
            end = day(p.get("until"))
            weekdays = p.get("weekdays", [])
            zone = ZoneInfo(school(actor).timezone)
            cursor = (
                dt(candidate.start_time).replace(tzinfo=timezone.utc).astimezone(zone)
            )
            duration = dt(candidate.end_time) - dt(candidate.start_time)
            if not weekdays or any(type(x) != int or x < 1 or x > 7 for x in weekdays):
                fail(422, "Select valid weekdays.")
            if not 0 <= (end - cursor.date()).days <= 60:
                fail(422, "Use a recurrence range of at most 60 days.")
            candidates = []
            while cursor.date() <= end:
                if cursor.isoweekday() in weekdays:
                    candidates.append(
                        trip_candidate(
                            actor,
                            {
                                **p,
                                "startTime": cursor.isoformat(),
                                "endTime": (cursor + duration).isoformat(),
                                "recurring": True,
                            },
                        )
                    )
                cursor += timedelta(days=1)
        if not candidates:
            fail(422, "The selected range contains no trips.")
        for t in candidates:
            problems = trip_issues(actor, t)
            if problems:
                fail(409, "\n".join(problems))
            if old:
                for key in [
                    "route",
                    "vehicle",
                    "driver",
                    "attendant",
                    "title",
                    "start_time",
                    "end_time",
                ]:
                    old.set(key, t.get(key))
                old.driver_confirmed = old.attendant_confirmed = 0
                old.status = "scheduled"
                save(old)
            else:
                t.insert(ignore_permissions=True, set_name=t.name)
        return {"id": candidates[0].name, "ids": [x.name for x in candidates]}
    clean(p, "id", "actor", "reason", "attendantId", "attendantUnavailable")
    t = trip(actor, text(p, "id"))
    if t.status in FINISHED:
        fail(409, "Completed and cancelled trip history cannot be changed.")
    if n == "trip.presence":
        require(actor, "driver", "attendant")
        operational(actor)
        if t.status not in {"scheduled", "ready", "interrupted"}:
            fail(409, "Confirm presence before start or after a replacement.")
        if (actor.role == "driver" and t.driver != actor.user_id) or (
            actor.role == "attendant" and t.attendant != actor.user_id
        ):
            fail(403, "Confirm only your own assigned presence.")
        if t.status == "interrupted" and actor.role != "attendant":
            fail(409, "Only the replacement attendant needs to confirm now.")
        problems = trip_issues(actor, t)
        if problems:
            fail(409, "\n".join(problems))
        t.set(
            "driver_confirmed" if actor.role == "driver" else "attendant_confirmed", 1
        )
        if t.status != "interrupted" and t.driver_confirmed and t.attendant_confirmed:
            t.status = "ready"
        from .tracking import heartbeat

        heartbeat(actor)
    elif n in {"trip.start", "trip.resume"}:
        require(actor, "driver")
        operational(actor)
        if t.driver != actor.user_id:
            fail(403, "Only the assigned driver starts or resumes this trip.")
        if t.status != ("ready" if n.endswith("start") else "interrupted"):
            fail(409, "Confirm both crew before start; interrupt before resuming.")
        if t.replacement_required:
            fail(
                409,
                "Assign and confirm a verified replacement attendant before resuming.",
            )
        problems = trip_issues(actor, t, True)
        if problems:
            fail(409, "\n".join(problems))
        for other in rows("Trip", actor.school_id):
            if (
                other.name != t.name
                and other.status in ACTIVE
                and shared_resources(other, t)
            ):
                fail(409, "This vehicle or crew already has an active trip.")
        from .tracking import both_online

        if not both_online(t):
            fail(
                409,
                "Both assigned crew must be online. Open their apps and refresh before starting.",
            )
        t.status = "active"
        if not t.route_snapshot_json:
            t.route_snapshot_json = dumps(route_view(get("Route", t.route)))
        notify(
            actor,
            "Trip started" if n.endswith("start") else "Trip resumed",
            t.title,
            t.route,
        )
    elif n == "trip.complete":
        require(actor, "driver", "attendant")
        operational(actor)
        if t.status not in ACTIVE:
            fail(409, "This trip has not started.")
        if not (
            t.driver_confirmed if actor.role == "driver" else t.attendant_confirmed
        ):
            fail(409, "Confirm your own presence before confirming completion.")
        if actor.role == "driver" and t.driver == actor.user_id:
            t.driver_completed = 1
        elif actor.role == "attendant" and t.attendant == actor.user_id:
            t.attendant_completed = 1
        else:
            fail(403, "Confirm only your own assigned completion.")
        if t.driver_completed and t.attendant_completed:
            t.status = "completed"
            notify(actor, "Trip completed", t.title, t.route)
        elif t.driver_completed:
            t.status = "completionPending"
    elif n == "trip.resolve":
        require(actor, "schoolAdmin")
        reason = text(p, "reason")
        if t.status != "completionPending":
            fail(409, "Only pending completion can be resolved.")
        t.status = "completed"
        t.notes_json = dumps([*loads(t.notes_json, []), "School resolution: " + reason])
        notify(
            actor,
            "Trip completed",
            "A school administrator resolved pending completion.",
            t.route,
        )
    elif n == "trip.cancel":
        require(actor, "schoolAdmin", "fleetManager")
        operational(actor)
        t.status = "cancelled"
        t.notes_json = dumps(
            [
                *loads(t.notes_json, []),
                text(p, "reason", "Cancelled by authorised fleet staff"),
            ]
        )
    elif n == "trip.interrupt":
        require(actor, "schoolAdmin", "fleetManager", "driver")
        operational(actor)
        if actor.role == "driver" and t.driver != actor.user_id:
            fail(403, "This is not your assigned trip.")
        if t.status != "active":
            fail(409, "Only an active trip may be interrupted.")
        reason = text(p, "reason")
        t.status = "interrupted"
        t.interruption_reason = reason
        t.replacement_required = int(
            bool(p.get("attendantUnavailable")) or "attendant" in reason.lower()
        )
        t.notes_json = dumps([*loads(t.notes_json, []), reason])
        notify(actor, "Trip interrupted", reason, t.route)
    elif n == "trip.replaceAttendant":
        require(actor, "schoolAdmin", "fleetManager")
        operational(actor)
        if t.status != "interrupted":
            fail(409, "Stop safely and interrupt before replacing crew.")
        replacement = user_id(text(p, "attendantId"), actor.school_id, "attendant")
        reason = text(p, "reason")
        if replacement == t.attendant:
            fail(422, "Choose a different verified attendant.")
        previous = t.attendant
        t.attendant = replacement
        problems = trip_issues(actor, t)
        if problems:
            fail(409, "\n".join(problems))
        t.attendant_confirmed = t.attendant_completed = t.replacement_required = 0
        t.notes_json = dumps(
            [
                *loads(t.notes_json, []),
                f"Attendant replaced: {external(previous)} -> {external(replacement)}. {reason}",
            ]
        )
    else:
        fail(422, "Unknown trip action.")
    save(t)
    return {"id": t.name, "status": t.status}


def staff(actor, n, p):
    if n == "staff.invite":
        require(actor, "schoolAdmin")
        clean(p, "name", "email", "phone", "staffRole")
        role = p.get("staffRole")
        if role not in STAFF:
            fail(422, "Select a staff role.")
        u, invitation = new_user(actor, p, role)
        insert(
            "Staff Profile",
            name=external(u.name),
            school=actor.school_id,
            user=u.name,
            role=role,
            status="Not Submitted",
        )
        return {"id": external(u.name), "invitation": invitation}
    clean(p, "id", "identity", "licence", "expiry", "approve", "reason")
    profile = scoped("Staff Profile", text(p, "id"), actor)
    if n == "staff.submit":
        if actor.role != "schoolAdmin" and actor.user_id != profile.user:
            fail(403, "Submit only your own personal documents.")
        if profile.status == "Suspended" and actor.role != "schoolAdmin":
            fail(403, "Suspended records need school intervention.")
        if any(
            t.status in ACTIVE and profile.user in {t.driver, t.attendant}
            for t in rows("Trip", actor.school_id)
        ):
            fail(409, "Complete the active trip before replacing eligibility records.")
        profile.identity_document = text(p, "identity")
        if not actor.is_demo and not frappe.db.exists(
            "File",
            {
                "name": profile.identity_document,
                "attached_to_doctype": "Sarathy Staff Profile",
                "attached_to_name": profile.name,
                "is_private": 1,
            },
        ):
            fail(
                409, "Upload an identity document attached to this staff record first."
            )
        if profile.role == "driver":
            expiry = day(p.get("expiry"))
            if expiry <= today(actor):
                fail(422, "Provide a future driving licence expiry.")
            profile.licence = text(p, "licence")
            profile.licence_expiry = expiry
        profile.status = "Submitted"
    elif n == "staff.beginReview":
        require(actor, "schoolAdmin")
        if profile.status != "Submitted":
            fail(409, "Only submitted records can enter review.")
        profile.status = "Under Review"
    elif n == "staff.review":
        require(actor, "schoolAdmin")
        profile.reason = text(p, "reason")
        if profile.user == actor.user_id:
            fail(403, "An independent administrator must review this record.")
        if p.get("approve"):
            if (
                not frappe.db.get_value(
                    "User", profile.user, "custom_sarathy_contact_verified"
                )
                or not profile.identity_document
                or (
                    profile.role == "driver"
                    and (
                        not profile.licence
                        or not profile.licence_expiry
                        or day(profile.licence_expiry) < today(actor)
                    )
                )
            ):
                fail(
                    409,
                    "Contact activation and valid submitted documents are required.",
                )
            if profile.status not in {"Submitted", "Under Review"}:
                fail(409, "Submit replacement documents before verification.")
            profile.status = "Verified"
        else:
            profile.status = "Rejected"
    elif n == "staff.suspend":
        require(actor, "schoolAdmin")
        profile.reason = text(p, "reason")
        profile.status = "Suspended"
        frappe.db.set_value(
            "Sarathy Session",
            {"school": actor.school_id, "user": profile.user},
            "revoked",
            1,
            update_modified=False,
        )
    else:
        fail(422, "Unknown staff action.")
    save(profile)
    return {"id": profile.name, "status": profile.status}


def people(actor, n, p):
    require(actor, "schoolAdmin")
    if n == "student.save":
        clean(
            p,
            "id",
            "name",
            "className",
            "admission",
            "admissionNumber",
            "routeId",
            "stop",
        )
        r = scoped("Route", text(p, "routeId"), actor)
        stop = text(p, "stop")
        if stop not in {x.stop_name for x in r.stops}:
            fail(422, "Select a stop on the selected route.")
        c = (
            scoped("Student", p["id"], actor)
            if p.get("id")
            else frappe.get_doc(
                {
                    "doctype": "Sarathy Student",
                    "__islocal": 1,
                    "name": uid("child-"),
                    "school": actor.school_id,
                }
            )
        )
        c.title = text(p, "name")
        c.class_name = text(p, "className")
        c.admission = text(p, "admission", p.get("admissionNumber"))
        c.route = r.name
        c.stop = stop
        save(c) if not c.is_new() else c.insert(
            ignore_permissions=True, set_name=c.name
        )
        return {"id": c.name}
    if n == "guardian.invite":
        clean(p, "name", "email", "phone", "childId")
        c = scoped("Student", text(p, "childId"), actor)
        u, inv = new_user(actor, p, "parent")
        insert(
            "Guardian Link",
            school=actor.school_id,
            student=c.name,
            guardian=u.name,
            approved=0,
        )
        return {"id": external(u.name), "invitation": inv}
    if n == "guardian.link":
        clean(p, "guardianId", "childId", "approved")
        c = scoped("Student", text(p, "childId"), actor)
        u = user_id(text(p, "guardianId"), actor.school_id, "parent")
        if p.get("approved") and not frappe.db.get_value(
            "User", u, "custom_sarathy_contact_verified"
        ):
            fail(
                409,
                "Verify the invited contact before independently approving the relationship.",
            )
        name = frappe.db.get_value(
            "Sarathy Guardian Link",
            {"school": actor.school_id, "student": c.name, "guardian": u},
            "name",
        )
        if name:
            d = get("Guardian Link", name)
            d.approved = int(bool(p.get("approved")))
            save(d)
        else:
            insert(
                "Guardian Link",
                school=actor.school_id,
                student=c.name,
                guardian=u,
                approved=int(bool(p.get("approved"))),
            )
        return {}
    fail(422, "Unknown people action.")


def fleet(actor, n, p):
    if n == "vehicle.draft":
        require(actor, "schoolAdmin")
        clean(
            p,
            "id",
            "registration",
            "manufacturer",
            "model",
            "year",
            "capacity",
            "seats",
            "chassis",
            "engine",
            "ownership",
            "driverId",
            "attendantId",
            "photo",
            "stage",
            "submit",
        )
        id = p.get("id")
        v = (
            scoped("Vehicle", id, actor)
            if id and frappe.db.exists("Sarathy Vehicle", id)
            else frappe.get_doc(
                {
                    "doctype": "Sarathy Vehicle",
                    "__islocal": 1,
                    "name": id or uid("bus-"),
                    "school": actor.school_id,
                    "odometer": 0,
                }
            )
        )
        if any(
            t.vehicle == v.name and t.status in ACTIVE
            for t in rows("Trip", actor.school_id)
        ):
            fail(409, "Complete the active trip before editing this vehicle.")
        v.registration = text(p, "registration", "Draft " + v.name)
        data = loads(v.data_json)
        for key in [
            "manufacturer",
            "model",
            "year",
            "chassis",
            "engine",
            "ownership",
            "driverId",
            "attendantId",
            "photo",
            "stage",
        ]:
            if key in p:
                data[key] = p[key]
        data["seats"] = int(p.get("capacity", p.get("seats", data.get("seats", 40))))
        if not 1 <= data["seats"] <= 100:
            fail(422, "Capacity must be from 1 to 100.")
        for key, role in [("driverId", "driver"), ("attendantId", "attendant")]:
            if data.get(key):
                user_id(data[key], actor.school_id, role)
        data.setdefault("name", "School bus")
        data.setdefault("fuelPercent", 0)
        v.data_json = dumps(data)
        v.approved = 0
        v.status = "Under Review" if p.get("submit") else "Draft"
        v.insert(ignore_permissions=True, set_name=v.name) if v.is_new() else save(v)
        return {"id": v.name}
    if n in {"vehicle.document.submit", "vehicle.document.renew"}:
        require(actor, "schoolAdmin", "fleetManager")
        operational(actor)
        clean(p, "id", "vehicleId", "type", "name", "number", "expiry", "demoAsset")
        previous = (
            scoped("Document", text(p, "id"), actor) if n.endswith("renew") else None
        )
        v = scoped(
            "Vehicle", previous.vehicle if previous else text(p, "vehicleId"), actor
        )
        type_ = previous.document_name if previous else text(p, "type", p.get("name"))
        expiry = day(
            p.get("expiry") or (today(actor) + timedelta(days=365)).isoformat()
        )
        if expiry < today(actor):
            fail(422, "Expiry must not be in the past.")
        old = rows("Document", actor.school_id, vehicle=v.name, document_name=type_)
        for d in old:
            d.status = "Superseded"
            save(d)
        d = insert(
            "Document",
            name=uid("doc-"),
            school=actor.school_id,
            vehicle=v.name,
            document_name=type_,
            number=text(p, "number", previous.number if previous else None),
            expiry=expiry,
            status="Uploaded",
            version=max([d.version for d in old], default=0) + 1,
            uploaded_by=actor.user_id,
        )
        if actor.is_demo and p.get("demoAsset", True):
            filename = (
                "insurance.png"
                if "insurance" in type_.lower()
                else "fitness.png"
                if "fitness" in type_.lower()
                else "registration.png"
            )
            file = attach(
                d,
                (RESOURCES / "demo-assets" / filename).read_bytes(),
                "FICTIONAL-" + filename,
            )
            d.file = file.file_url
            save(d)
        v.approved = 0
        v.status = "Under Review"
        save(v)
        return {"id": d.name}
    if n == "vehicle.document.review":
        require(actor, "schoolAdmin")
        clean(p, "id", "approve", "reason")
        d = scoped("Document", text(p, "id"), actor)
        d.reason = text(p, "reason")
        if p.get("approve") and (
            not d.file
            or not frappe.db.exists("File", {"file_url": d.file, "is_private": 1})
            or not d.expiry
            or day(d.expiry) < today(actor)
            or d.status == "Superseded"
        ):
            fail(409, "Upload a valid document version before verification.")
        d.status = "Verified" if p.get("approve") else "Rejected"
        d.reviewed_by = actor.user_id
        save(d)
        v = scoped("Vehicle", d.vehicle, actor)
        v.approved = 0
        v.status = "Under Review"
        save(v)
        return {"id": d.name}
    if n == "vehicle.approve":
        require(actor, "schoolAdmin")
        clean(p, "id")
        v = scoped("Vehicle", text(p, "id"), actor)
        problems = vehicle_issues(actor, v)
        if problems:
            fail(409, "\n".join(problems))
        v.approved = 1
        v.status = "Operational"
        save(v)
        return {"id": v.name}
    fail(422, "Unknown vehicle action.")


def route_save(actor, p):
    require(actor, "schoolAdmin")
    clean(p, "id", "name", "stops", "code", "distance")
    r = (
        scoped("Route", p["id"], actor)
        if p.get("id")
        else frappe.get_doc(
            {
                "doctype": "Sarathy Route",
                "__islocal": 1,
                "name": uid("route-"),
                "school": actor.school_id,
            }
        )
    )
    if any(
        t.route == r.name and t.status in ACTIVE for t in rows("Trip", actor.school_id)
    ):
        fail(409, "Complete active trips before changing this route.")
    if (
        not isinstance(p.get("stops"), list)
        or len(p["stops"]) < 2
        or len(p["stops"]) > 50
    ):
        fail(422, "Provide between 2 and 50 ordered stops.")
    if not r.is_new():
        for t in rows("Trip", actor.school_id, route=r.name):
            if t.status in FINISHED and not t.route_snapshot_json:
                t.route_snapshot_json = dumps(route_view(r))
                save(t)
    stops = []
    for stop in p["stops"]:
        clean(stop, "id", "name", "time", "latitude", "longitude")
        if not {"name", "time", "latitude", "longitude"} <= stop.keys():
            fail(422, "Every stop needs a name, HH:mm time and real coordinates.")
        lat, lon = stop["latitude"], stop["longitude"]
        if (
            type(lat) not in {int, float}
            or type(lon) not in {int, float}
            or not math.isfinite(lat)
            or not math.isfinite(lon)
            or abs(lat) > 90
            or abs(lon) > 180
        ):
            fail(422, "Enter finite, valid latitude/longitude coordinates.")
        if not re.fullmatch(r"(?:[01]\d|2[0-3]):[0-5]\d", str(stop["time"])):
            fail(422, "Enter each stop time as HH:mm.")
        stops.append(
            {
                "stop_name": text(stop, "name"),
                "time": stop["time"],
                "latitude": lat,
                "longitude": lon,
            }
        )
    r.title = text(p, "name")
    r.code = p.get("code", r.code or "R" + uid()[:5])
    r.distance = p.get("distance", r.distance or "")
    r.geometry_json = None
    r.set("stops", stops)
    r.insert(ignore_permissions=True, set_name=r.name) if r.is_new() else save(r)
    notify(actor, "Route updated", r.title, r.name)
    return {"id": r.name}


def maintenance(actor, n, p):
    require(actor, "fleetManager", "driver")
    operational(actor)
    clean(
        p,
        "id",
        "vehicleId",
        "title",
        "date",
        "type",
        "description",
        "cost",
        "complete",
        "reading",
        "odometer",
        "litres",
        "details",
        "passed",
    )
    if n == "maintenance.complete":
        require(actor, "fleetManager")
        m = scoped("Maintenance", text(p, "id"), actor)
        m.complete = 1
        save(m)
        return {"id": m.name}
    v = scoped("Vehicle", text(p, "vehicleId", p.get("id")), actor)
    if (
        actor.role == "driver"
        and loads(v.data_json).get("driverId") != external(actor.user_id)
        and not any(
            t.driver == actor.user_id and t.vehicle == v.name
            for t in rows("Trip", actor.school_id)
        )
    ):
        fail(403, "This is not your assigned vehicle.")
    reading = p.get("reading", p.get("odometer"))
    if reading is not None:
        if (
            type(reading) not in {int, float}
            or int(reading) != reading
            or reading < v.odometer
        ):
            fail(409, "Odometer must be a whole number and cannot decrease.")
        v.odometer = int(reading)
    cost = float(p.get("cost") or 0)
    if cost < 0:
        fail(422, "Cost cannot be negative.")
    if n == "fuel.record" and float(p.get("litres") or 0) <= 0:
        fail(422, "Enter a positive fuel quantity.")
    kind = {
        "odometer.record": "Odometer",
        "fuel.record": "Fuel",
        "inspection.record": "Inspection",
    }.get(n, p.get("type", "Service"))
    description = (
        p.get("description")
        or p.get("details")
        or (
            str(p.get("litres")) + " litres; " + str(v.odometer) + " km"
            if n == "fuel.record"
            else "Manual reading " + str(v.odometer) + " km"
        )
    )
    complete = bool(p.get("complete", n != "maintenance.save"))
    if n == "inspection.record" and not p.get("passed"):
        v.status = "Restricted"
        v.approved = 0
        complete = False
    m = insert(
        "Maintenance",
        name=uid("record-"),
        school=actor.school_id,
        vehicle=v.name,
        title=p.get("title", kind + " record"),
        record_type=kind,
        description=description,
        cost=cost,
        complete=int(complete),
        date=dt(p["date"], school(actor).timezone) if p.get("date") else now(),
    )
    save(v)
    return {"id": m.name}


def communication(actor, n, p):
    if n == "incident.report":
        require(actor, "schoolAdmin", "fleetManager", "driver", "attendant")
        operational(actor)
        clean(p, "tripId", "type", "description", "notifyParents", "delayMinutes")
        t = trip(actor, text(p, "tripId"))
        if t.status in FINISHED:
            fail(409, "Do not change completed trip history.")
        i = insert(
            "Incident",
            name=uid("INC-"),
            school=actor.school_id,
            trip=t.name,
            incident_type=text(p, "type"),
            description=text(p, "description"),
            reporter=actor.user_id,
            time=now(),
        )
        t.operational_status = i.incident_type
        t.delay_minutes = max(0, int(p.get("delayMinutes", 0)))
        save(t)
        if p.get("notifyParents"):
            notify(
                actor, "Trip update", i.incident_type + ": " + i.description, t.route
            )
        return {"id": i.name}
    if n == "incident.resolve":
        require(actor, "schoolAdmin", "fleetManager")
        operational(actor)
        clean(p, "id", "resolution")
        i = scoped("Incident", text(p, "id"), actor)
        i.resolution = text(p, "resolution")
        i.resolved = 1
        save(i)
        return {"id": i.name}
    require(actor, "schoolAdmin")
    clean(p, "id", "title", "message", "routeId", "withdraw", "status")
    a = (
        scoped("Announcement", p["id"], actor)
        if p.get("id")
        else frappe.get_doc(
            {
                "doctype": "Sarathy Announcement",
                "__islocal": 1,
                "name": uid("ann-"),
                "school": actor.school_id,
            }
        )
    )
    old = {"title": a.title, "message": a.message, "status": a.status}
    if p.get("routeId"):
        scoped("Route", p["routeId"], actor)
    a.title = text(p, "title", a.title)
    a.message = text(p, "message", a.message)
    a.route = p.get("routeId")
    a.status = (
        "Withdrawn"
        if n == "announcement.withdraw" or p.get("withdraw")
        else p.get("status", "Published")
    )
    if a.status not in {"Draft", "Published", "Withdrawn"}:
        fail(422, "Invalid publication state.")
    a.time = now()
    a.history_json = dumps(
        [
            *loads(a.history_json, []),
            {
                "at": iso(now()),
                "actor": external(actor.user_id),
                "before": old,
                "after": a.status,
            },
        ]
    )
    a.insert(ignore_permissions=True, set_name=a.name) if a.is_new() else save(a)
    if a.status == "Published":
        notify(actor, "School announcement", a.title, a.route)
    return {"id": a.name}


def administration(actor, n, p):
    s = school(actor)
    if n == "administrator.invite":
        require(actor, "schoolAdmin")
        clean(p, "name", "email", "phone")
        u, inv = new_user(actor, p, "schoolAdmin")
        return {"id": external(u.name), "invitation": inv}
    if n in {"administrator.activate", "administrator.primary"}:
        require(actor, "schoolAdmin")
        clean(p, "id", "active")
        u = user_id(text(p, "id"), actor.school_id, "schoolAdmin", active=False)
        name = frappe.db.get_value(
            "Sarathy User Membership",
            {"school": actor.school_id, "user": u, "role": "schoolAdmin"},
            "name",
        )
        if not name:
            fail(404, "Administrator not found in this school.")
        m = get("User Membership", name)
        if n.endswith("primary"):
            if not m.active or not frappe.db.get_value(
                "User", u, "custom_sarathy_contact_verified"
            ):
                fail(409, "Choose an active, contact-verified school administrator.")
            for member in rows("User Membership", actor.school_id, role="schoolAdmin"):
                member.is_primary = int(member.name == m.name)
                save(member)
        else:
            value = bool(p.get("active"))
            others = [
                x
                for x in rows(
                    "User Membership", actor.school_id, role="schoolAdmin", active=1
                )
                if x.name != m.name
            ]
            if value and not frappe.db.get_value(
                "User", u, "custom_sarathy_contact_verified"
            ):
                fail(409, "The invited administrator must verify the contact first.")
            if not value and not others:
                fail(409, "Retain at least one active school administrator.")
            m.active = int(value)
            if not value and m.is_primary:
                m.is_primary = 0
                others[0].is_primary = 1
                save(others[0])
            save(m)
            if not value:
                frappe.db.set_value(
                    "Sarathy Session",
                    {"membership": m.name},
                    "revoked",
                    1,
                    update_modified=False,
                )
        return {"id": external(u)}
    if n == "school.profile":
        require(actor, "schoolAdmin")
        clean(p, "name", "address", "phone", "email", "city")
        prefs = loads(s.settings_json)
        if "name" in p:
            s.title = text(p, "name")
        s.settings_json = dumps(
            {**prefs, **{k: v for k, v in p.items() if k != "name"}}
        )
        save(s)
        return {"id": s.name}
    if n == "school.onboardingComplete":
        require(actor, "schoolAdmin")
        clean(p)
        prefs = loads(s.settings_json)
        if not prefs.get("address") or not prefs.get("phone"):
            fail(409, "Complete the school address and phone first.")
        s.settings_json = dumps({**prefs, "onboarded": True})
        s.status = "Onboarding Complete"
        save(s)
        return {"id": s.name}
    if n == "school.preferences":
        require(actor, "schoolAdmin")
        clean(p, "language", "units", "reminderDays", "pendingReminder", "channels")
        if p.get("language", "English") not in {"English", "Malayalam", "Hindi"}:
            fail(422, "Unsupported language preference.")
        if p.get("units", "km") not in {"km", "Kilometres", "Kilometers"}:
            fail(422, "Use kilometre units.")
        days = p.get("reminderDays", [])
        if type(days) in {int, float}:
            days = [int(days)]
        if not isinstance(days, list) or any(
            type(x) != int or x < 1 or x > 365 for x in days
        ):
            fail(422, "Reminder days must be between 1 and 365.")
        if "reminderDays" in p:
            p["reminderDays"] = days
        if p.get("pendingReminder", 1) < 1 or p.get("pendingReminder", 1) > 1440:
            fail(422, "Use a pending reminder between 1 and 1440 minutes.")
        s.settings_json = dumps({**loads(s.settings_json), **p})
        save(s)
        return {"id": s.name}
    if n == "school.documentPolicy":
        require(actor, "schoolAdmin")
        clean(p, "type", "required", "mandatoryDocumentTypes")
        prefs = loads(s.settings_json)
        required = list(
            p.get("mandatoryDocumentTypes", prefs.get("mandatoryDocumentTypes", []))
        )
        if "type" in p:
            if p.get("required") and p["type"] not in required:
                required.append(text(p, "type"))
            elif not p.get("required"):
                required = [x for x in required if x != p["type"]]
        if not required or any(
            not isinstance(x, str) or not x.strip() for x in required
        ):
            fail(422, "Retain a non-empty required document checklist.")
        s.settings_json = dumps({**prefs, "mandatoryDocumentTypes": required})
        save(s)
        for v in rows("Vehicle", actor.school_id):
            if vehicle_issues(actor, v):
                v.approved = 0
                v.status = "Restricted"
                save(v)
        return {"id": s.name}
    require(actor, "superAdmin")
    clean(p, "id", "name", "city", "contact", "email", "reason", "active")
    target = get("School", p["id"]) if p.get("id") else None
    if target and actor.demo_account and not target.is_demo:
        fail(404, "School not found.")
    if n == "school.invite":
        target = insert(
            "School",
            name=uid("SCH-"),
            title=text(p, "name"),
            is_demo=int(actor.demo_account),
            status="Invited",
            timezone="Asia/Kolkata",
            revision=1,
            settings_json=dumps(
                {
                    "city": p.get("city", ""),
                    "contact": text(p, "contact"),
                    "email": text(p, "email"),
                    "onboarded": False,
                    "mandatoryDocumentTypes": [
                        "Registration certificate",
                        "Insurance",
                        "Fitness certificate",
                    ],
                }
            ),
        )
        scoped_actor = identity.Actor(
            actor.user_id,
            "schoolAdmin",
            target.name,
            bool(target.is_demo),
            actor.session_id,
            actor.demo_account,
        )
        u, inv = new_user(
            scoped_actor,
            {"name": text(p, "contact"), "email": text(p, "email")},
            "schoolAdmin",
        )
        return {"id": target.name, "invitation": inv}
    if not target:
        fail(404, "School not found.")
    prefs = loads(target.settings_json)
    if n == "school.onboarding":
        if not target.is_demo:
            fail(
                403,
                "Real onboarding must be completed by the invited school administrator.",
            )
        target.settings_json = dumps({**prefs, "onboarded": True})
        target.status = "Onboarding Complete"
    elif n == "school.activate":
        if not prefs.get("onboarded"):
            fail(409, "Complete school onboarding before activation.")
        target.status = "Active"
    elif n == "school.suspend":
        text(p, "reason")
        target.status = "Active" if p.get("active") else "Suspended"
    else:
        fail(422, "Unknown platform action.")
    save(target)
    return {"id": target.name}


def execute(actor, body):
    clean(body, "name", "payload", "idempotencyKey", "expectedVersion")
    name = text(body, "name")
    p = body.get("payload", {})
    key = text(body, "idempotencyKey")
    if not 8 <= len(key) <= 100:
        fail(422, "Use a request identifier between 8 and 100 characters.")
    if not isinstance(p, dict):
        fail(422, "The command payload must be an object.")
    # Serialise school allocation decisions; no overlapping crew/resource writes.
    frappe.db.sql(
        "SELECT name FROM `tabSarathy School` WHERE name=%s FOR UPDATE",
        (actor.school_id,),
    )
    s = school(actor)
    fingerprint = hashlib.sha256(
        json.dumps(
            {"name": name, "payload": p, "role": actor.role},
            sort_keys=True,
            separators=(",", ":"),
            default=str,
        ).encode()
    ).hexdigest()
    old = frappe.db.get_value(
        "Sarathy Command Receipt",
        {"school": actor.school_id, "user": actor.user_id, "key": key},
        ["body_hash", "result_json"],
        as_dict=True,
    )
    if old:
        if old.body_hash != fingerprint:
            fail(409, "This request identifier was already used for different data.")
        from .workspace import snapshot

        return {
            "workspace": snapshot(actor),
            "result": loads(old.result_json),
            "revision": s.revision,
            "replayed": True,
        }
    if (
        body.get("expectedVersion") is not None
        and body["expectedVersion"] != s.revision
    ):
        fail(
            409,
            "School data changed. Refresh and review the latest record before saving.",
        )
    if (
        s.status != "Active"
        and actor.role != "superAdmin"
        and name
        not in {
            "school.profile",
            "school.onboardingComplete",
            "notification.read",
            "notification.readAll",
        }
    ):
        fail(403, "This school is not active for operations.")
    for field in {
        "approve",
        "approved",
        "active",
        "required",
        "submit",
        "complete",
        "passed",
        "notifyParents",
        "withdraw",
        "recurring",
        "demoAsset",
        "attendantUnavailable",
        "photo",
    } & p.keys():
        if type(p[field]) != bool:
            fail(422, field + " must be true or false.")
    for field in {
        "cost",
        "reading",
        "odometer",
        "litres",
        "seats",
        "capacity",
        "delayMinutes",
        "stage",
        "pendingReminder",
    } & p.keys():
        if p[field] is not None and (
            type(p[field]) not in {int, float} or not math.isfinite(p[field])
        ):
            fail(422, field + " must be a finite number.")
    if name.startswith("trip."):
        result = trips(actor, name, p)
    elif name.startswith("staff."):
        result = staff(actor, name, p)
    elif name in {"student.save", "guardian.invite", "guardian.link"}:
        result = people(actor, name, p)
    elif name.startswith("vehicle."):
        result = fleet(actor, name, p)
    elif name == "route.save":
        result = route_save(actor, p)
    elif name in {
        "maintenance.save",
        "maintenance.complete",
        "odometer.record",
        "fuel.record",
        "inspection.record",
    }:
        result = maintenance(actor, name, p)
    elif name in {
        "incident.report",
        "incident.resolve",
        "announcement.save",
        "announcement.withdraw",
    }:
        result = communication(actor, name, p)
    elif name in {"notification.read", "notification.readAll"}:
        clean(p, "id")
        from .workspace import snapshot

        visible = {x["id"] for x in snapshot(actor)["notifications"]}
        ids = [text(p, "id")] if name.endswith(".read") else visible
        for id in ids:
            if id not in visible:
                fail(404, "Notification not found.")
            if not frappe.db.exists(
                "Sarathy Notification Read", {"notification": id, "user": actor.user_id}
            ):
                insert(
                    "Notification Read",
                    school=actor.school_id,
                    notification=id,
                    user=actor.user_id,
                )
        result = {}
    elif name.startswith("administrator.") or name.startswith("school."):
        result = administration(actor, name, p)
    else:
        fail(422, "Unknown or unsupported command.")
    s.reload()
    s.revision += 1
    save(s)
    audit(
        actor,
        name,
        str(result.get("id", p.get("id", ""))),
        dumps({k: v for k, v in p.items() if k not in {"password", "token"}})[:10000],
    )
    insert(
        "Command Receipt",
        school=actor.school_id,
        user=actor.user_id,
        key=key,
        body_hash=fingerprint,
        result_json=dumps(result),
    )
    frappe.db.commit()
    from .workspace import snapshot

    return {"workspace": snapshot(actor), "result": result, "revision": s.revision}
