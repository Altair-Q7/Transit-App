"""Actual Frappe/MariaDB tests in an isolated UUID tenant; never reset St. Carlos."""

from datetime import datetime, timedelta, timezone
from dataclasses import replace
from zoneinfo import ZoneInfo
import secrets, time
import frappe
from sarathy.services import store as s, commands as c, identity as i, workspace as w

frappe.init(site="sarathy.local")
frappe.connect()
frappe.set_user("Administrator")
frappe.in_test = True
frappe.flags.in_test = True
tag = "qa-" + secrets.token_hex(6)
schools = []
users = []
passed = []
print("Workflow QA tenant prefix:", tag, flush=True)


def create_school():
    d = s.insert(
        "School",
        name=tag + "-" + str(len(schools)),
        title="Workflow QA",
        is_demo=1,
        status="Active",
        timezone="Asia/Kolkata",
        revision=1,
        settings_json=s.dumps({"mandatoryDocumentTypes": ["Insurance"]}),
    )
    schools.append(d.name)
    return d


def principal(school, role, tag_=None):
    id = tag + "-" + (tag_ or role)
    email = id + "@qa.invalid"
    u = frappe.get_doc(
        {
            "doctype": "User",
            "email": email,
            "first_name": role,
            "enabled": 1,
            "user_type": "Website User",
            "send_welcome_email": 0,
            "custom_sarathy_id": id,
            "custom_sarathy_demo": 1,
            "custom_sarathy_contact_verified": 1,
        }
    ).insert(ignore_permissions=True)
    users.append(u.name)
    m = s.insert(
        "User Membership",
        school=school.name,
        user=u.name,
        role=role,
        active=1,
        is_primary=int(role == "schoolAdmin"),
    )
    if role in s.STAFF:
        s.insert(
            "Staff Profile",
            name=id,
            school=school.name,
            user=u.name,
            role=role,
            status="Verified",
            identity_document="Fictional-QA",
            licence="Fictional-QA",
            licence_expiry=s.now().date() + timedelta(days=365),
        )
    session = s.insert(
        "Session",
        school=school.name,
        user=u.name,
        membership=m.name,
        access_hash=secrets.token_hex(32),
        refresh_hash=secrets.token_hex(32),
        expires_at=s.now() + timedelta(days=1),
        access_expires_at=s.now() + timedelta(minutes=10),
        revoked=0,
    )
    return i.Actor(u.name, role, school.name, True, session.name, True)


def command(a, name, p, key=None, version=None):
    body = {"name": name, "payload": p, "idempotencyKey": key or secrets.token_hex(12)}
    if version is not None:
        body["expectedVersion"] = version
    return c.execute(a, body)


def expect(status, fn, detail=None):
    try:
        fn()
    except i.ApiError as e:
        assert e.status == status, (e.status, e.detail, status)
        if detail:
            assert detail in e.detail, (detail, e.detail)
        frappe.db.rollback()
    else:
        raise AssertionError("Expected HTTP " + str(status))


def expiry_calendar_boundary(admin, manager, driver, vehicle, document):
    """Prove that local midnight expires yesterday's documents before UTC does."""
    real_now = s.now
    frozen = datetime(2030, 1, 1, 20, 0)  # 01:30 on 2 January in Kolkata.
    frappe.db.savepoint("qa_expiry_calendar")

    def rejects(status, operation):
        try:
            operation()
        except i.ApiError as error:
            assert error.status == status, (status, error.status, error.detail)
        else:
            raise AssertionError("Expected local-calendar expiry rejection")

    try:
        s.now = lambda: frozen
        local_day = frozen.date() + timedelta(days=1)
        assert s.today(admin) == local_day
        frappe.db.set_value(
            "Sarathy School", admin.school_id, "timezone", "UTC", update_modified=False
        )
        assert s.today(admin) == frozen.date()
        frappe.db.set_value(
            "Sarathy School",
            admin.school_id,
            "timezone",
            "Asia/Kolkata",
            update_modified=False,
        )
        profile = frappe.db.get_value(
            "Sarathy Staff Profile",
            {"school": admin.school_id, "user": driver.user_id},
            "name",
        )
        frappe.db.set_value(
            "Sarathy Staff Profile",
            profile,
            "licence_expiry",
            frozen.date(),
            update_modified=False,
        )
        frappe.db.set_value(
            "Sarathy Document", document, "expiry", frozen.date(), update_modified=False
        )
        assert not s.eligible(admin, driver.user_id, "driver")
        assert any(
            "Insurance" in issue
            for issue in s.vehicle_issues(admin, s.get("Vehicle", vehicle), False)
        )
        rejects(
            409,
            lambda: c.fleet(
                admin,
                "vehicle.document.review",
                {"id": document, "approve": True, "reason": "QA calendar review"},
            ),
        )
        rejects(
            422,
            lambda: c.fleet(
                manager,
                "vehicle.document.submit",
                {
                    "vehicleId": vehicle,
                    "type": "Insurance",
                    "number": "QA expired",
                    "expiry": frozen.date().isoformat(),
                    "demoAsset": False,
                },
            ),
        )
        frappe.db.set_value(
            "Sarathy Staff Profile",
            profile,
            "status",
            "Submitted",
            update_modified=False,
        )
        rejects(
            409,
            lambda: c.staff(
                admin,
                "staff.review",
                {"id": profile, "approve": True, "reason": "QA calendar review"},
            ),
        )
        rejects(
            422,
            lambda: c.staff(
                driver,
                "staff.submit",
                {
                    "id": profile,
                    "identity": "FICTIONAL-QA",
                    "licence": "FICTIONAL-QA",
                    "expiry": local_day.isoformat(),
                },
            ),
        )
        default = c.fleet(
            manager,
            "vehicle.document.submit",
            {
                "vehicleId": vehicle,
                "type": "Insurance",
                "number": "QA calendar default",
                "demoAsset": False,
            },
        )
        assert s.day(s.get("Document", default["id"]).expiry) == local_day + timedelta(
            days=365
        )
    finally:
        s.now = real_now
        frappe.db.rollback(save_point="qa_expiry_calendar")


try:
    school = create_school()
    admin = principal(school, "schoolAdmin")
    manager = principal(school, "fleetManager")
    driver = principal(school, "driver")
    attendant = principal(school, "attendant")
    parent = principal(school, "parent")
    frappe.db.commit()
    # Imported memberships and later role changes still represent one person for
    # vehicle allocation and independent driver/attendant confirmations.
    driver2 = principal(school, "driver", "second-driver")
    replacement = principal(school, "attendant", "replacement-attendant")
    dual_membership = s.insert(
        "User Membership",
        school=school.name,
        user=driver.user_id,
        role="attendant",
        active=1,
    )
    dual_session = s.insert(
        "Session",
        school=school.name,
        user=driver.user_id,
        membership=dual_membership.name,
        access_hash=secrets.token_hex(32),
        refresh_hash=secrets.token_hex(32),
        expires_at=s.now() + timedelta(days=1),
        access_expires_at=s.now() + timedelta(minutes=10),
        revoked=0,
    )
    dual_attendant = replace(driver, role="attendant", session_id=dual_session.name)
    frappe.db.commit()
    route = command(
        admin,
        "route.save",
        {
            "name": "QA morning",
            "code": "QA1",
            "distance": "2 km",
            "stops": [
                {
                    "name": "First",
                    "time": "07:30",
                    "latitude": 10.01,
                    "longitude": 76.34,
                },
                {
                    "name": "School",
                    "time": "08:00",
                    "latitude": 10.02,
                    "longitude": 76.35,
                },
            ],
        },
    )["result"]["id"]
    other_route = command(
        admin,
        "route.save",
        {
            "name": "QA separate service",
            "code": "QA2",
            "stops": [
                {
                    "name": "Other first",
                    "time": "11:00",
                    "latitude": 10.03,
                    "longitude": 76.36,
                },
                {
                    "name": "Other school",
                    "time": "12:00",
                    "latitude": 10.04,
                    "longitude": 76.37,
                },
            ],
        },
    )["result"]["id"]
    assert s.get("Route", route).code == "QA1" and len(s.get("Route", route).stops) == 2
    expect(
        422,
        lambda: command(
            admin,
            "route.save",
            {
                "id": route,
                "name": "Broken",
                "stops": [
                    {
                        "name": "First",
                        "time": "bad",
                        "latitude": 10.01,
                        "longitude": 76.34,
                    },
                    {
                        "name": "School",
                        "time": "08:00",
                        "latitude": 10.02,
                        "longitude": 76.35,
                    },
                ],
            },
        ),
    )
    assert s.get("Route", route).title == "QA morning"
    passed.append("route coordinates/times validation and transactional rollback")
    vehicle = command(
        admin,
        "vehicle.draft",
        {
            "registration": tag,
            "manufacturer": "QA",
            "model": "QA bus",
            "year": "2026",
            "capacity": 40,
            "chassis": tag,
            "engine": tag,
            "driverId": s.external(driver.user_id),
            "attendantId": s.external(attendant.user_id),
            "photo": True,
        },
    )["result"]["id"]
    doc = command(
        manager,
        "vehicle.document.submit",
        {
            "vehicleId": vehicle,
            "type": "Insurance",
            "number": "FICTIONAL-QA",
            "expiry": (s.now().date() + timedelta(days=365)).isoformat(),
        },
    )["result"]["id"]
    expect(
        403,
        lambda: command(
            manager,
            "vehicle.document.review",
            {"id": doc, "approve": True, "reason": "Attempted self approval"},
        ),
    )
    command(
        admin,
        "vehicle.document.review",
        {"id": doc, "approve": True, "reason": "Fictional QA certificate reviewed"},
    )
    command(admin, "vehicle.approve", {"id": vehicle})
    assert s.get("Vehicle", vehicle).approved
    passed.append("actual private document, role-separated review and vehicle approval")
    expiry_calendar_boundary(admin, manager, driver, vehicle, doc)
    passed.append(
        "licence/document eligibility, reviews and renewal defaults use the school calendar across UTC midnight"
    )
    # School administrators may perform the school's upload and initial review as
    # separate audited actions; a fleet manager cannot approve these documents.
    other_vehicle = command(
        admin,
        "vehicle.draft",
        {
            "registration": tag + "-other",
            "manufacturer": "QA",
            "model": "Second QA bus",
            "capacity": 40,
            "chassis": tag + "-other",
            "engine": tag + "-other",
            "driverId": s.external(driver2.user_id),
            "attendantId": s.external(attendant.user_id),
            "photo": True,
        },
    )["result"]["id"]
    other_doc = command(
        admin,
        "vehicle.document.submit",
        {
            "vehicleId": other_vehicle,
            "type": "Insurance",
            "number": "FICTIONAL-QA-OTHER",
            "expiry": (s.now().date() + timedelta(days=365)).isoformat(),
        },
    )["result"]["id"]
    command(
        admin,
        "vehicle.document.review",
        {
            "id": other_doc,
            "approve": True,
            "reason": "School initial verification of fictional certificate",
        },
    )
    command(admin, "vehicle.approve", {"id": other_vehicle})
    assert (
        s.get("Document", other_doc).uploaded_by
        == s.get("Document", other_doc).reviewed_by
        == admin.user_id
    )
    passed.append(
        "school document upload and separate initial verification are permitted"
    )
    day = (s.now() + timedelta(days=2)).date()
    payload = {
        "routeId": route,
        "vehicleId": vehicle,
        "driverId": s.external(driver.user_id),
        "attendantId": s.external(attendant.user_id),
        "title": "QA journey",
        "startTime": str(day) + "T07:30:00",
        "endTime": str(day) + "T08:15:00",
    }
    expect(
        409,
        lambda: command(
            manager, "trip.save", {**payload, "attendantId": s.external(driver.user_id)}
        ),
        detail="different people",
    )
    result = command(manager, "trip.save", payload, key=tag + "-same")
    trip_id = result["result"]["id"]
    replay = command(
        manager, "trip.save", dict(reversed(list(payload.items()))), key=tag + "-same"
    )
    assert replay["replayed"] and replay["result"]["id"] == trip_id
    expect(
        409,
        lambda: command(
            manager, "trip.save", {**payload, "title": "Changed"}, key=tag + "-same"
        ),
    )
    expect(409, lambda: command(manager, "trip.save", payload))
    expect(
        409,
        lambda: command(
            manager,
            "trip.save",
            {
                **payload,
                "vehicleId": other_vehicle,
                "driverId": s.external(driver2.user_id),
                "attendantId": s.external(driver.user_id),
            },
        ),
        detail="overlaps",
    )
    expect(
        409,
        lambda: command(
            manager,
            "trip.save",
            {
                **payload,
                "startTime": str(day) + "T09:00:00",
                "endTime": str(day) + "T10:00:00",
            },
            version=0,
        ),
    )
    assert len(s.rows("Trip", school.name)) == 1
    passed.append("canonical idempotency, resource overlap and stale-version rejection")
    expect(
        403, lambda: command(admin, "trip.presence", {"id": trip_id, "actor": "driver"})
    )
    command(driver, "trip.presence", {"id": trip_id, "actor": "attendant"})
    assert (
        s.get("Trip", trip_id).driver_confirmed
        and not s.get("Trip", trip_id).attendant_confirmed
    )
    expect(409, lambda: command(driver, "trip.start", {"id": trip_id}))
    command(attendant, "trip.presence", {"id": trip_id})
    command(driver, "trip.start", {"id": trip_id})
    assert s.get("Trip", trip_id).route_snapshot_json
    passed.append("server-derived independent crew identity and driver-only initiation")
    # Simulate an imported role reassignment while an old driver assignment still
    # exists. Allocation must use user identity across both role columns.
    driver_profile = frappe.db.get_value(
        "Sarathy Staff Profile", {"school": school.name, "user": driver.user_id}, "name"
    )
    frappe.db.set_value("Sarathy Staff Profile", driver_profile, "role", "attendant")
    frappe.db.commit()
    later = command(
        manager,
        "trip.save",
        {
            **payload,
            "routeId": other_route,
            "vehicleId": other_vehicle,
            "driverId": s.external(driver2.user_id),
            "attendantId": s.external(driver.user_id),
            "startTime": str(day) + "T11:00:00",
            "endTime": str(day) + "T12:00:00",
        },
    )["result"]["id"]
    command(driver2, "trip.presence", {"id": later})
    command(dual_attendant, "trip.presence", {"id": later})
    expect(
        409,
        lambda: command(driver2, "trip.start", {"id": later}),
        detail="already has an active trip",
    )
    command(
        admin,
        "trip.cancel",
        {"id": later, "reason": "UUID QA active-resource test completed"},
    )
    frappe.db.set_value("Sarathy Staff Profile", driver_profile, "role", "driver")
    frappe.db.commit()
    passed.append(
        "same-person dual crew rejection and cross-role scheduled/active allocation conflicts"
    )
    command(
        driver,
        "incident.report",
        {
            "tripId": trip_id,
            "type": "Delay",
            "description": "Private QA technical report",
            "notifyParents": True,
            "delayMinutes": 5,
        },
    )
    child = command(
        admin,
        "student.save",
        {
            "name": "QA child",
            "className": "1A",
            "admission": tag,
            "routeId": route,
            "stop": "First",
        },
    )["result"]["id"]
    command(
        admin,
        "guardian.link",
        {"guardianId": s.external(parent.user_id), "childId": child, "approved": False},
    )
    pending = w.snapshot(parent)
    assert all(
        not pending[key]
        for key in ["children", "trips", "routes", "vehicles", "staff", "tracking"]
    )
    expect(
        403,
        lambda: command(
            parent,
            "guardian.link",
            {
                "guardianId": s.external(parent.user_id),
                "childId": child,
                "approved": True,
            },
        ),
    )
    command(
        admin,
        "guardian.link",
        {"guardianId": s.external(parent.user_id), "childId": child, "approved": True},
    )
    ps = w.snapshot(parent)
    assert (
        len(ps["children"]) == 1
        and not ps["incidents"]
        and not ps["documents"]
        and not ps["audit"]
    )
    visible_vehicle_ids = {v["id"] for v in ps["vehicles"]}
    assert other_vehicle not in visible_vehicle_ids
    assert all(
        set(member["vehicleIds"]) <= visible_vehicle_ids for member in ps["staff"]
    )
    assert all(
        not member["email"]
        and not member["phone"]
        and not member["licence"]
        and not member["identityDocument"]
        for member in ps["staff"]
    )
    assert all(
        not {"chassis", "engine", "ownership", "odometer"} & v.keys()
        for v in ps["vehicles"]
    )
    passed.append("approved guardian child/trip scope and internal-data privacy")
    record = command(
        manager,
        "maintenance.save",
        {
            "vehicleId": vehicle,
            "title": "Private QA service",
            "description": "Internal workshop information",
            "cost": 100,
        },
    )["result"]["id"]
    command(
        admin,
        "announcement.save",
        {
            "title": "QA operations",
            "message": "Verified crew operational update",
            "routeId": route,
        },
    )
    own_notice = s.notify(
        admin, "Personal QA verification", "For this manager only", user=manager.user_id
    )
    frappe.db.commit()
    profile = frappe.db.get_value(
        "Sarathy Staff Profile",
        {"school": school.name, "user": manager.user_id},
        "name",
    )
    frappe.db.set_value("Sarathy Staff Profile", profile, "status", "Submitted")
    frappe.db.commit()
    restricted = w.snapshot(manager)
    assert all(
        not restricted[key]
        for key in [
            "trips",
            "routes",
            "vehicles",
            "documents",
            "incidents",
            "maintenance",
            "announcements",
            "tracking",
            "audit",
            "children",
            "guardians",
        ]
    )
    assert (
        len(restricted["staff"]) == 1
        and restricted["staff"][0]["id"] == s.external(manager.user_id)
        and restricted["staff"][0]["vehicleIds"] == []
    )
    assert {n["id"] for n in restricted["notifications"]} == {own_notice.name}
    expect(403, lambda: command(manager, "maintenance.complete", {"id": record}))
    frappe.db.set_value("Sarathy Staff Profile", profile, "status", "Verified")
    frappe.db.commit()
    assert any(m["id"] == record for m in w.snapshot(manager)["maintenance"])
    passed.append(
        "unverified fleet manager sees only own profile and personal notices, with operational writes blocked"
    )
    command(driver, "trip.complete", {"id": trip_id})
    assert s.get("Trip", trip_id).status == "completionPending"
    expect(
        403,
        lambda: command(manager, "trip.resolve", {"id": trip_id, "reason": "Attempt"}),
    )
    command(
        admin,
        "trip.resolve",
        {"id": trip_id, "reason": "Verified crew safety by phone during QA"},
    )
    final = s.get("Trip", trip_id)
    assert final.status == "completed" and not final.attendant_completed
    expect(
        409,
        lambda: command(
            admin, "trip.cancel", {"id": trip_id, "reason": "Attempt history mutation"}
        ),
    )
    passed.append("pending completion intervention retains actual attendant history")
    # An operational replacement must independently join before it can attest to
    # the trip, and the former attendant loses access immediately.
    replacement_trip = command(
        manager,
        "trip.save",
        {
            **payload,
            "startTime": str(day) + "T09:00:00",
            "endTime": str(day) + "T10:00:00",
        },
    )["result"]["id"]
    command(driver, "trip.presence", {"id": replacement_trip})
    command(attendant, "trip.presence", {"id": replacement_trip})
    command(driver, "trip.start", {"id": replacement_trip})
    expect(
        409,
        lambda: command(
            manager,
            "trip.replaceAttendant",
            {
                "id": replacement_trip,
                "attendantId": s.external(replacement.user_id),
                "reason": "QA replacement",
            },
        ),
    )
    command(
        driver,
        "trip.interrupt",
        {
            "id": replacement_trip,
            "reason": "Attendant unavailable during UUID QA",
            "attendantUnavailable": True,
        },
    )
    expect(409, lambda: command(driver, "trip.resume", {"id": replacement_trip}))
    command(
        manager,
        "trip.replaceAttendant",
        {
            "id": replacement_trip,
            "attendantId": s.external(replacement.user_id),
            "reason": "Fictional verified replacement assigned",
        },
    )
    expect(404, lambda: command(attendant, "trip.complete", {"id": replacement_trip}))
    expect(
        409,
        lambda: command(replacement, "trip.complete", {"id": replacement_trip}),
        detail="presence",
    )
    expect(409, lambda: command(driver, "trip.resume", {"id": replacement_trip}))
    command(replacement, "trip.presence", {"id": replacement_trip})
    command(driver, "trip.resume", {"id": replacement_trip})
    command(replacement, "trip.complete", {"id": replacement_trip})
    assert s.get("Trip", replacement_trip).status == "active"
    command(driver, "trip.complete", {"id": replacement_trip})
    completed = s.get("Trip", replacement_trip)
    assert (
        completed.status == "completed"
        and completed.driver_completed
        and completed.attendant_completed
    )
    passed.append(
        "replacement presence, immediate former-crew access removal and actual two-crew completion"
    )
    command(
        admin,
        "guardian.link",
        {"guardianId": s.external(parent.user_id), "childId": child, "approved": False},
    )
    revoked = w.snapshot(parent)
    assert all(
        not revoked[key]
        for key in ["children", "trips", "routes", "vehicles", "staff", "tracking"]
    )
    passed.append(
        "unapproved and revoked guardian relationships expose no child or trip workspace"
    )
    expect(
        409,
        lambda: command(
            admin,
            "administrator.activate",
            {"id": s.external(admin.user_id), "active": False},
        ),
    )
    passed.append("final active school administrator continuity")
    other = create_school()
    other_admin = principal(other, "schoolAdmin", "other-admin")
    frappe.db.commit()
    expect(404, lambda: command(other_admin, "vehicle.approve", {"id": vehicle}))
    expect(
        404,
        lambda: command(
            other_admin,
            "trip.cancel",
            {"id": trip_id, "reason": "Cross-school attempt"},
        ),
    )
    assert not w.snapshot(other_admin)["vehicles"]
    passed.append("cross-school mutation and snapshot isolation")
    monday = day + timedelta(days=(7 - day.weekday()) % 7)
    recurrence = {
        **payload,
        "startTime": str(monday) + "T04:00:00",
        "endTime": str(monday) + "T05:00:00",
        "until": str(monday + timedelta(days=7)),
        "weekdays": [1],
    }
    generated = command(manager, "trip.recurring", recurrence)["result"]["ids"]
    for id in generated:
        assert (
            s.dt(s.get("Trip", id).start_time)
            .replace(tzinfo=timezone.utc)
            .astimezone(ZoneInfo("Asia/Kolkata"))
            .isoweekday()
            == 1
        )
    passed.append("recurrence uses school timezone for early-morning services")
    other_membership = s.insert(
        "User Membership",
        school=other.name,
        user=driver.user_id,
        role="driver",
        active=1,
    )
    other_session = s.insert(
        "Session",
        school=other.name,
        user=driver.user_id,
        membership=other_membership.name,
        access_hash=secrets.token_hex(32),
        refresh_hash=secrets.token_hex(32),
        expires_at=s.now() + timedelta(days=1),
        access_expires_at=s.now() + timedelta(minutes=10),
        revoked=0,
    )
    frappe.db.commit()
    command(
        admin,
        "staff.suspend",
        {"id": driver_profile, "reason": "UUID QA school-scoped suspension"},
    )
    assert (
        s.get("Session", driver.session_id).revoked
        and s.get("Session", dual_session.name).revoked
    )
    assert not s.get("Session", other_session.name).revoked
    passed.append(
        "staff suspension revokes only this school sessions, preserving other-school access"
    )
finally:
    frappe.db.rollback()
    frappe.set_user("Administrator")
    for type_ in [
        "Location Sample",
        "Tracking Session",
        "Crew Presence",
        "Notification Read",
        "Notification",
        "Command Receipt",
        "Audit Event",
        "Incident",
        "Guardian Link",
        "Student",
        "Maintenance",
        "Announcement",
        "Trip",
        "Document",
        "Vehicle",
        "Staff Profile",
        "Invitation",
        "Challenge",
        "Session",
        "User Membership",
    ]:
        for id in schools:
            if type_ == "Document":
                for d in s.rows("Document", id):
                    for f in frappe.get_all(
                        "File",
                        filters={
                            "attached_to_doctype": d.doctype,
                            "attached_to_name": d.name,
                        },
                        pluck="name",
                    ):
                        frappe.delete_doc(
                            "File", f, force=True, ignore_permissions=True
                        )
            frappe.db.delete("Sarathy " + type_, {"school": id})
    for id in schools:
        for r in s.rows("Route", id):
            frappe.delete_doc(r.doctype, r.name, force=True, ignore_permissions=True)
    frappe.db.commit()
    for email in users:
        for attempt in range(4):
            try:
                for contact in frappe.get_all(
                    "Contact", filters={"user": email}, pluck="name"
                ):
                    frappe.delete_doc(
                        "Contact", contact, force=True, ignore_permissions=True
                    )
                if frappe.db.exists("User", email):
                    frappe.delete_doc(
                        "User", email, force=True, ignore_permissions=True
                    )
                frappe.db.commit()
                break
            except frappe.QueryDeadlockError:
                frappe.db.rollback()
                if attempt == 3:
                    raise
                time.sleep(0.2 * (attempt + 1))
    for id in schools:
        frappe.delete_doc("Sarathy School", id, force=True, ignore_permissions=True)
    frappe.db.commit()
    frappe.destroy()
print("PASS", len(passed), "workflow groups, including UUID-only fixture cleanup")
for item in passed:
    print(" -", item)
