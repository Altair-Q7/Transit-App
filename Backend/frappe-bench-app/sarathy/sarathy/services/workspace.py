"""Role-filtered read model shared by React and Flutter."""

import frappe
from .store import *
from .identity import user_view


def vehicle_view(actor, vehicle):
    data = loads(vehicle.data_json)
    if actor.role == "parent":
        # Guardians need to identify the bus and its assigned crew, not access
        # chassis, engine, ownership or fleet operating records.
        data = {
            key: value
            for key, value in data.items()
            if key
            in {"name", "manufacturer", "model", "seats", "driverId", "attendantId"}
        }
    result = {
        **data,
        "id": vehicle.name,
        "registration": vehicle.registration,
        "status": vehicle.status,
        "approved": bool(vehicle.approved),
    }
    if actor.role != "parent":
        result["odometer"] = vehicle.odometer
    return result


def snapshot(actor):
    s = school(actor)
    prefs = loads(s.settings_json)
    privileged = actor.role in MANAGERS | {"superAdmin"}
    profile_name = frappe.db.get_value(
        "Sarathy Staff Profile", {"school": s.name, "user": actor.user_id}, "name"
    )
    restricted = actor.role in STAFF and (
        not profile_name or get("Staff Profile", profile_name).status != "Verified"
    )
    trips = (
        [t for t in rows("Trip", s.name) if can_read_trip(actor, t)]
        if not restricted
        else []
    )
    route_ids = {t.route for t in trips}
    vehicle_ids = {t.vehicle for t in trips}
    if actor.role == "parent":
        route_ids |= approved_routes(actor)
    vehicles = rows("Vehicle", s.name)
    if actor.role in {"driver", "attendant"} and not restricted:
        key = "driverId" if actor.role == "driver" else "attendantId"
        vehicle_ids |= {
            v.name
            for v in vehicles
            if loads(v.data_json).get(key) == external(actor.user_id)
        }
    people = {actor.user_id} | {t.driver for t in trips} | {t.attendant for t in trips}
    staff = []
    for p in rows("Staff Profile", s.name):
        own = p.user == actor.user_id
        if (not privileged and p.user not in people) or (restricted and not own):
            continue
        u = frappe.get_doc("User", p.user)
        ident = external(p.user)
        private = own or privileged
        staff.append(
            {
                "id": ident,
                "name": u.full_name,
                "email": u.name if private else "",
                "phone": u.mobile_no or "" if private else "",
                "role": p.role,
                "status": p.status,
                "licence": p.licence or "" if private else "",
                "licenceExpiry": iso(p.licence_expiry) if private else None,
                "identityDocument": p.identity_document or "" if private else "",
                "contactVerified": bool(u.custom_sarathy_contact_verified),
                "vehicleIds": [
                    v.name
                    for v in vehicles
                    if not restricted
                    and (privileged or v.name in vehicle_ids)
                    and ident
                    in {
                        loads(v.data_json).get("driverId"),
                        loads(v.data_json).get("attendantId"),
                    }
                ],
            }
        )
    vehicles = [
        v for v in vehicles if (privileged or v.name in vehicle_ids) and not restricted
    ]
    routes = [
        r
        for r in rows("Route", s.name)
        if (privileged or r.name in route_ids) and not restricted
    ]
    children = []
    guardians = []
    links = rows("Guardian Link", s.name)
    for c in rows("Student", s.name):
        if actor.role == "schoolAdmin" or (
            actor.role == "parent"
            and any(
                l.student == c.name and l.guardian == actor.user_id and l.approved
                for l in links
            )
        ):
            children.append(
                {
                    "id": c.name,
                    "name": c.title,
                    "className": c.class_name,
                    "admissionNumber": c.admission,
                    "routeId": c.route,
                    "stop": c.stop,
                    "initials": "".join(v[0] for v in c.title.split()[:2]),
                    "approved": True,
                }
            )
    if actor.role in {"schoolAdmin", "parent"}:
        for m in rows("User Membership", s.name, role="parent"):
            if actor.role == "parent" and m.user != actor.user_id:
                continue
            u = frappe.get_doc("User", m.user)
            own = [l for l in links if l.guardian == m.user]
            guardians.append(
                {
                    "id": external(u.name),
                    "name": u.full_name,
                    "email": u.name,
                    "phone": u.mobile_no or "",
                    "childIds": [l.student for l in own],
                    "approvedChildIds": [l.student for l in own if l.approved],
                    "contactVerified": bool(u.custom_sarathy_contact_verified),
                }
            )
    documents = []
    if actor.role in MANAGERS | {"driver"}:
        for d in rows("Document", s.name):
            if d.vehicle and any(v.name == d.vehicle for v in vehicles):
                documents.append(
                    {
                        "id": d.name,
                        "vehicleId": d.vehicle,
                        "name": d.document_name,
                        "number": d.number or "",
                        "expiry": iso(d.expiry),
                        "status": d.status,
                        "version": d.version,
                        "asset": "",
                        "downloadUrl": f"{frappe.conf.host_name}/api/method/sarathy.api.download_document?document_id={d.name}"
                        if d.file
                        else None,
                    }
                )
    announcements = [
        a
        for a in rows("Announcement", s.name)
        if not restricted
        and (
            actor.role == "schoolAdmin"
            or (
                a.status == "Published"
                and (not a.route or a.route in route_ids or privileged)
            )
        )
    ]
    notifications = []
    for n in rows("Notification", s.name):
        if restricted and n.user != actor.user_id:
            continue
        if n.user and n.user != actor.user_id:
            continue
        if n.route and n.route not in route_ids and not privileged:
            continue
        notifications.append(
            {
                "id": n.name,
                "title": n.title,
                "message": n.message,
                "time": iso(n.time),
                "routeId": n.route,
                "read": bool(
                    frappe.db.exists(
                        "Sarathy Notification Read",
                        {"notification": n.name, "user": actor.user_id},
                    )
                ),
            }
        )
    admins = []
    if actor.role == "schoolAdmin":
        for m in rows("User Membership", s.name, role="schoolAdmin"):
            u = frappe.get_doc("User", m.user)
            admins.append(
                {
                    "id": external(u.name),
                    "name": u.full_name,
                    "email": u.name,
                    "active": bool(m.active),
                    "primary": bool(m.is_primary),
                    "contactVerified": bool(u.custom_sarathy_contact_verified),
                }
            )
    schools = rows("School") if actor.role == "superAdmin" else [s]
    if actor.demo_account:
        schools = [x for x in schools if x.is_demo]
    from .tracking import view

    return {
        "currentUser": user_view(actor),
        "school": {
            "id": s.name,
            "name": s.title,
            "isDemo": bool(s.is_demo),
            "timezone": s.timezone,
            "mandatoryDocumentTypes": prefs.get("mandatoryDocumentTypes", []),
        },
        "revision": s.revision,
        "serverTime": iso(now()),
        "schools": [
            {
                "id": x.name,
                "name": x.title,
                "status": x.status,
                "isDemo": bool(x.is_demo),
                **{
                    k: v
                    for k, v in loads(x.settings_json).items()
                    if k
                    in {"city", "address", "phone", "email", "contact", "onboarded"}
                },
            }
            for x in schools
        ],
        "administrators": admins,
        "staff": staff,
        "guardians": guardians,
        "children": children,
        "vehicles": [vehicle_view(actor, v) for v in vehicles],
        "documents": documents,
        "routes": [route_view(r) for r in routes],
        "trips": [trip_view(t) for t in trips],
        "incidents": [
            {
                "id": i.name,
                "tripId": i.trip,
                "type": i.incident_type,
                "description": i.description,
                "reporter": title(i.reporter),
                "time": iso(i.time),
                "resolved": bool(i.resolved),
                "resolution": i.resolution or "",
            }
            for i in rows("Incident", s.name)
            if not restricted
            and actor.role != "parent"
            and (privileged or i.trip in {t.name for t in trips})
        ],
        "announcements": [
            {
                "id": a.name,
                "title": a.title,
                "message": a.message,
                "audience": a.route or "Whole school",
                "routeId": a.route,
                "time": iso(a.time),
                "status": a.status,
                "history": loads(a.history_json, []),
            }
            for a in announcements
        ],
        "maintenance": [
            {
                "id": m.name,
                "vehicleId": m.vehicle,
                "title": m.title,
                "date": iso(m.date),
                "type": m.record_type,
                "description": m.description,
                "cost": float(m.cost or 0),
                "complete": bool(m.complete),
            }
            for m in rows("Maintenance", s.name)
            if not restricted
            and (
                actor.role in MANAGERS
                or (actor.role == "driver" and m.vehicle in vehicle_ids)
            )
        ],
        "notifications": notifications,
        "audit": [
            {
                "action": a.action,
                "detail": a.detail,
                "time": iso(a.time),
                "actor": title(a.actor),
                "recordId": a.record_id,
            }
            for a in rows("Audit Event", s.name)
        ]
        if actor.role in {"schoolAdmin", "superAdmin"}
        else [],
        "tracking": [view(actor, t) for t in trips if t.status in ACTIVE],
        "config": {
            **prefs,
            "locationUpdateSeconds": int(
                frappe.conf.get("sarathy_location_update_seconds", 10)
            ),
            "locationStaleSeconds": 30,
            "persistent": True,
            "backend": "frappe",
            "geoapifyConfigured": bool(frappe.conf.get("geoapify_api_key")),
            "mapStyleLightUrl": str(frappe.conf.host_name)
            + "/api/method/sarathy.api.map_style?theme=light",
            "mapStyleDarkUrl": str(frappe.conf.host_name)
            + "/api/method/sarathy.api.map_style?theme=dark",
        },
    }
