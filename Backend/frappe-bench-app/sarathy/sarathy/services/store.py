"""Small explicit Frappe repository and shared school-scope rules."""

from datetime import datetime, timezone, date
from zoneinfo import ZoneInfo
from uuid import uuid4
import json, math
import frappe
from .identity import ApiError, require

ACTIVE = {"active", "interrupted", "completionPending"}
FINISHED = {"completed", "cancelled"}
MANAGERS = {"schoolAdmin", "fleetManager"}
STAFF = {"fleetManager", "driver", "attendant"}


def fail(status, message):
    raise ApiError(status, message)


def now():
    return datetime.now(timezone.utc).replace(tzinfo=None)


def iso(value):
    if not value:
        return None
    if isinstance(value, str) and len(value) == 10:
        return value
    if isinstance(value, str):
        value = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if isinstance(value, date) and not isinstance(value, datetime):
        return value.isoformat()
    return (
        value.replace(tzinfo=value.tzinfo or timezone.utc)
        .astimezone(timezone.utc)
        .isoformat()
    )


def dt(value, zone="Asia/Kolkata"):
    if isinstance(value, datetime):
        return (
            value.astimezone(timezone.utc).replace(tzinfo=None)
            if value.tzinfo
            else value
        )
    try:
        value = datetime.fromisoformat(str(value).replace("Z", "+00:00"))
        return (
            (value.replace(tzinfo=ZoneInfo(zone)) if value.tzinfo is None else value)
            .astimezone(timezone.utc)
            .replace(tzinfo=None)
        )
    except (ValueError, TypeError):
        fail(422, "Enter a valid ISO date and time.")


def day(value):
    try:
        return date.fromisoformat(str(value)[:10])
    except (ValueError, TypeError):
        fail(422, "Enter a valid ISO date.")


def loads(value, default=None):
    if value is None or value == "":
        return default if default is not None else {}
    return json.loads(value) if isinstance(value, str) else value


def dumps(value):
    return json.dumps(value, separators=(",", ":"), default=str, allow_nan=False)


def uid(prefix=""):
    return prefix + str(uuid4())


def rows(type_, school=None, **filters):
    if school:
        filters["school"] = school
    return [
        frappe.get_doc("Sarathy " + type_, x.name)
        for x in frappe.get_all(
            "Sarathy " + type_, filters=filters, fields=["name"], limit_page_length=0
        )
    ]


def get(type_, id):
    if not id or not frappe.db.exists("Sarathy " + type_, id):
        fail(404, type_ + " was not found.")
    return frappe.get_doc("Sarathy " + type_, id)


def scoped(type_, id, actor):
    doc = get(type_, id)
    if doc.school != actor.school_id:
        fail(404, "This record was not found in your school.")
    return doc


def insert(type_, **values):
    return frappe.get_doc({"doctype": "Sarathy " + type_, **values}).insert(
        ignore_permissions=True, set_name=values.get("name")
    )


def save(doc):
    return doc.save(ignore_permissions=True)


def external(user):
    return frappe.db.get_value("User", user, "custom_sarathy_id") or user


def user_id(value, school=None, role=None, active=True):
    user = frappe.db.get_value("User", {"custom_sarathy_id": value}, "name") or (
        value if frappe.db.exists("User", value) else None
    )
    if not user:
        fail(404, "Account not found.")
    filters = {"user": user}
    if active:
        filters["active"] = 1
    if school:
        filters["school"] = school
    if role:
        filters["role"] = role
    if not frappe.db.exists("Sarathy User Membership", filters):
        fail(404, "Account not found in this school and role.")
    return user


def title(user):
    return frappe.db.get_value("User", user, "full_name") or user or "System"


def clean(p, *keys):
    if not isinstance(p, dict):
        fail(422, "The request payload must be an object.")
    if set(p) - set(keys):
        fail(422, "Unexpected fields: " + ", ".join(sorted(set(p) - set(keys))))


def text(p, key, default=None):
    value = p.get(key, default)
    if not isinstance(value, str) or not value.strip():
        fail(422, "Enter " + key + ".")
    if len(value) > 10000:
        fail(422, key + " is too long.")
    return value.strip()


def school(actor):
    return get("School", actor.school_id)


def today(actor):
    """Expiry dates follow the school's calendar, while stored instants use UTC."""
    zone = ZoneInfo(school(actor).timezone or "Asia/Kolkata")
    stamp = now()
    return stamp.replace(tzinfo=stamp.tzinfo or timezone.utc).astimezone(zone).date()


def settings(actor):
    return loads(school(actor).settings_json)


def audit(actor, action, record="", detail=""):
    return insert(
        "Audit Event",
        school=actor.school_id,
        actor=actor.user_id,
        action=action,
        record_id=record,
        detail=detail,
        time=now(),
    )


def notify(actor, title_, message, route=None, user=None):
    return insert(
        "Notification",
        school=actor.school_id,
        user=user,
        route=route,
        title=title_,
        message=message,
        time=now(),
    )


def operational(actor):
    if school(actor).status != "Active":
        fail(403, "This school is not active for operations.")
    if actor.role in STAFF:
        p = frappe.db.get_value(
            "Sarathy Staff Profile",
            {"school": actor.school_id, "user": actor.user_id},
            "status",
        )
        if p != "Verified":
            fail(403, "Independent school verification is required before operations.")


def approved_routes(actor):
    students = [
        x.student
        for x in rows(
            "Guardian Link", actor.school_id, guardian=actor.user_id, approved=1
        )
    ]
    return {get("Student", id).route for id in students}


def can_read_trip(actor, t):
    if t.school != actor.school_id:
        return False
    if actor.role in MANAGERS | {"superAdmin"}:
        return True
    if actor.role == "driver":
        return t.driver == actor.user_id
    if actor.role == "attendant":
        return t.attendant == actor.user_id
    return actor.role == "parent" and t.route in approved_routes(actor)


def trip(actor, id):
    t = scoped("Trip", id, actor)
    if not can_read_trip(actor, t):
        fail(404, "Trip not found.")
    return t


def eligible(actor, user, role):
    u = frappe.get_doc("User", user) if frappe.db.exists("User", user) else None
    name = frappe.db.get_value(
        "Sarathy Staff Profile",
        {"school": actor.school_id, "user": user, "role": role},
        "name",
    )
    p = get("Staff Profile", name) if name else None
    member = frappe.db.exists(
        "Sarathy User Membership",
        {"school": actor.school_id, "user": user, "role": role, "active": 1},
    )
    return bool(
        u
        and u.enabled
        and u.custom_sarathy_contact_verified
        and member
        and p
        and p.status == "Verified"
        and (
            role != "driver"
            or (
                p.licence and p.licence_expiry and day(p.licence_expiry) >= today(actor)
            )
        )
    )


def vehicle_issues(actor, v, check_crew=True):
    issues = []
    data = loads(v.data_json)
    docs = rows("Document", actor.school_id, vehicle=v.name)
    for name in settings(actor).get(
        "mandatoryDocumentTypes",
        ["Registration certificate", "Insurance", "Fitness certificate"],
    ):
        if not any(
            d.document_name == name
            and d.status == "Verified"
            and d.expiry
            and day(d.expiry) >= today(actor)
            and d.file
            and frappe.db.exists("File", {"file_url": d.file, "is_private": 1})
            for d in docs
        ):
            issues.append(
                name
                + " requires an uploaded, valid and independently verified document."
            )
    if not data.get("photo"):
        issues.append("A vehicle identification photo is required.")
    for key in ["model", "manufacturer", "chassis", "engine"]:
        if not data.get(key):
            issues.append("Complete the vehicle " + key + ".")
    if check_crew:
        for key, role in [("driverId", "driver"), ("attendantId", "attendant")]:
            try:
                user = user_id(data.get(key), actor.school_id, role)
            except ApiError:
                user = None
            if not user or not eligible(actor, user, role):
                issues.append("Assign a verified " + role + ".")
    return issues


def shared_resources(left, right):
    # A person cannot drive one bus while attending another, even when their
    # account legitimately holds both school roles.
    return left.vehicle == right.vehicle or bool(
        {left.driver, left.attendant} & {right.driver, right.attendant}
    )


def trip_issues(actor, t, presence=False):
    v = scoped("Vehicle", t.vehicle, actor)
    scoped("Route", t.route, actor)
    issues = []
    if t.driver == t.attendant:
        issues.append("The driver and attendant must be different people.")
    if not v.approved or v.status != "Operational":
        issues.append("Vehicle is not operationally approved.")
    issues += vehicle_issues(actor, v, False)
    if not eligible(actor, t.driver, "driver"):
        issues.append("The driver is unverified, suspended or has an expired licence.")
    if not eligible(actor, t.attendant, "attendant"):
        issues.append("The attendant is not eligible.")
    for other in rows("Trip", actor.school_id):
        if other.name == t.name or other.status in FINISHED:
            continue
        shared = shared_resources(other, t)
        if shared and (
            (
                dt(t.start_time) < dt(other.end_time)
                and dt(t.end_time) > dt(other.start_time)
            )
            or (t.status in ACTIVE and other.status in ACTIVE)
        ):
            issues.append("Vehicle or crew overlaps " + other.name + ".")
    if presence and not (t.driver_confirmed and t.attendant_confirmed):
        issues.append("Both crew must independently confirm presence.")
    return issues


def route_view(r):
    return {
        "id": r.name,
        "name": r.title,
        "code": r.code,
        "distance": r.distance or "",
        "geometry": loads(r.geometry_json, None) if r.geometry_json else None,
        "stops": [
            {
                "id": s.name,
                "name": s.stop_name,
                "time": s.time,
                "latitude": s.latitude,
                "longitude": s.longitude,
            }
            for s in r.stops
        ],
    }


def trip_view(t):
    return {
        "id": t.name,
        "routeId": t.route,
        "vehicleId": t.vehicle,
        "driverId": external(t.driver),
        "attendantId": external(t.attendant),
        "title": t.title,
        "startTime": iso(t.start_time),
        "endTime": iso(t.end_time),
        "status": t.status,
        "driverConfirmed": bool(t.driver_confirmed),
        "attendantConfirmed": bool(t.attendant_confirmed),
        "driverCompletion": bool(t.driver_completed),
        "attendantCompletion": bool(t.attendant_completed),
        "operationalStatus": t.operational_status,
        "delayMinutes": t.delay_minutes,
        "recurring": bool(t.recurring),
        "notes": loads(t.notes_json, []),
        "routeSnapshot": loads(t.route_snapshot_json)
        if t.route_snapshot_json
        else None,
        "locationMode": t.location_mode,
        "replacementRequired": bool(t.replacement_required),
        "interruptionReason": t.interruption_reason or "",
    }
