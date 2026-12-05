"""A narrow native Desk surface for MFA-elevated platform administrators.

The Desk role grants access to the custom page, never ERP DocType permissions.
Native password login alone cannot read this service's aggregate: an ordinary
Sarathy bearer session, issued after this user's MFA, is required for data/actions.
"""

from __future__ import annotations

import json

import frappe
from frappe.defaults import set_user_default, clear_default

from . import identity, store

ROLE = "Sarathy Platform Administrator"
MODULE_PROFILE = "Sarathy Platform"
PAGE = "sarathy-platform"
ALLOWED_ACTIONS = {
    "school.invite",
    "school.onboarding",
    "school.activate",
    "school.suspend",
}


def _error(exc):
    frappe.db.rollback()
    frappe.local.response["http_status_code"] = exc.status
    return {"detail": exc.detail}


def _members(user, exclude=None):
    if not frappe.db.table_exists(identity.MEMBERSHIP):
        return []
    names = frappe.get_all(
        identity.MEMBERSHIP,
        filters={"user": user, "role": "superAdmin", "active": 1},
        fields=["name"],
        order_by="creation asc, name asc",
    )
    eligible = []
    for row in names:
        if row.name == exclude:
            continue
        member = frappe.get_doc(identity.MEMBERSHIP, row.name)
        try:
            identity._member_user(member)
        except identity.ApiError:
            continue
        eligible.append(member)
    return eligible


def ensure_role():
    """Available before app schema/page sync, using only Frappe's core Role."""
    role = (
        frappe.get_doc("Role", ROLE)
        if frappe.db.exists("Role", ROLE)
        else frappe.get_doc({"doctype": "Role", "role_name": ROLE})
    )
    # v16's website login accepts a URL route here, while Desk boot uses the
    # per-user desktop:home_page Page name configured below.
    values = {
        "desk_access": 1,
        "is_custom": 1,
        "disabled": 0,
        "home_page": "desk/" + PAGE,
    }
    changed = any(role.get(field) != value for field, value in values.items())
    role.update(values)
    if role.is_new():
        role.insert(ignore_permissions=True)
    elif changed:
        role.save(ignore_permissions=True)


def ensure_configuration():
    """Create only our Role/Module Profile; never grant business ERP roles."""
    ensure_role()
    profile = (
        frappe.get_doc("Module Profile", MODULE_PROFILE)
        if frappe.db.exists("Module Profile", MODULE_PROFILE)
        else frappe.get_doc(
            {"doctype": "Module Profile", "module_profile_name": MODULE_PROFILE}
        )
    )
    desired = sorted(
        name for name in frappe.get_all("Module Def", pluck="name") if name != "Sarathy"
    )
    # Native Module Profile updates enqueue user synchronisation and hold a lock
    # until a worker processes it. Repeated bootstrap must not save an identical
    # profile, especially before workers start on a fresh production site.
    changed = [row.module for row in profile.block_modules] != desired
    if profile.is_new() or changed:
        profile.set("block_modules", [{"module": name} for name in desired])
        if profile.is_new():
            profile.insert(ignore_permissions=True)
        else:
            profile.save(ignore_permissions=True)


def sync_user(user, exclude_membership=None):
    """Grant/remove our managed Desk access using current server memberships."""
    if user in {None, "Administrator", "Guest"} or not frappe.db.exists("User", user):
        return
    doc = frappe.get_doc("User", user)
    current = {row.role for row in doc.roles}
    eligible = bool(_members(user, exclude_membership))
    if eligible:
        doc.user_type = "System User"
        doc.module_profile = MODULE_PROFILE
        doc.default_workspace = None
        if ROLE not in current:
            doc.append("roles", {"role": ROLE})
        doc.send_welcome_email = 0
        doc.save(ignore_permissions=True)
        set_user_default("desktop:home_page", PAGE, user=user)
    elif ROLE in current:
        doc.set("roles", [{"role": role} for role in current if role != ROLE])
        if doc.module_profile == MODULE_PROFILE:
            doc.module_profile = None
            doc.set("block_modules", [])
            remaining = current - {ROLE, "All", "Guest", "Desk User"}
            if not any(
                frappe.db.get_value("Role", role, "desk_access") for role in remaining
            ):
                doc.user_type = "Website User"
        doc.save(ignore_permissions=True)
        clear_default(key="desktop:home_page", value=PAGE, parent=user)
    frappe.clear_cache(user=user)


def provision():
    """Idempotent migration of this site's active platform members only."""
    ensure_configuration()
    candidates = set(
        frappe.get_all(
            identity.MEMBERSHIP, filters={"role": "superAdmin"}, pluck="user"
        )
    )
    candidates.update(
        frappe.get_all(
            "Has Role", filters={"parenttype": "User", "role": ROLE}, pluck="parent"
        )
    )
    for user in sorted(candidates):
        sync_user(user)


def membership_changed(doc, method=None):
    if not frappe.db.exists("Role", ROLE):
        return
    old = doc.get_doc_before_save() if method != "on_trash" else None
    if doc.role == "superAdmin" or (old and old.role == "superAdmin"):
        sync_user(doc.user, doc.name if method == "on_trash" else None)
        if old and old.user != doc.user:
            sync_user(old.user)


def _native_member(school_id=None):
    user = frappe.session.user
    if user == "Guest":
        store.fail(401, "Sign in to the native Sarathy Desk first.")
    if frappe.db.get_value(
        "User", user, "user_type"
    ) != "System User" or ROLE not in frappe.get_roles(user):
        store.fail(403, "An active platform administrator membership is required.")
    members = _members(user)
    if school_id is not None:
        if not isinstance(school_id, str) or len(school_id) > 140:
            store.fail(422, "Enter a valid School ID.")
        members = [member for member in members if member.school == school_id]
    if not members:
        store.fail(403, "An active platform administrator membership is required.")
    return frappe.get_doc("User", user), members[0]


@frappe.whitelist(methods=["POST"])
def request_code(schoolId=None):
    try:
        user, member = _native_member(schoolId)
        identity._issuance_limits("desk-mfa", user.email)
        result = identity._challenge(user, member, "mfa")
        frappe.db.commit()
        return result
    except identity.ApiError as exc:
        return _error(exc)


@frappe.whitelist(methods=["POST"])
def verify_code(challengeId, code):
    try:
        user, _ = _native_member()
        body = identity._body(
            {"challengeId": challengeId, "code": code}, {"challengeId", "code"}
        )
        identity._text(body, "challengeId", maximum=140)
        challenge = identity._get(identity.CHALLENGE, challengeId)
        member = (
            identity._get(identity.MEMBERSHIP, challenge.membership)
            if challenge
            else None
        )
        if (
            not challenge
            or challenge.user != user.name
            or challenge.purpose != "mfa"
            or not member
            or member.user != user.name
            or member.role != "superAdmin"
        ):
            identity._throttle("desk-mfa:invalid-binding", user.name, 10)
            store.fail(
                400, "The verification code is invalid or belongs to another account."
            )
        result = identity.verify(body)
        frappe.db.commit()
        return result
    except identity.ApiError as exc:
        return _error(exc)


def _actor():
    actor = getattr(frappe.local, "sarathy_actor", None) or identity.authenticate()
    identity.actor_membership(actor)
    identity.require(actor, "superAdmin")
    return actor


def _school_rows(kind, ids):
    if not ids:
        return []
    names = frappe.get_all(
        "Sarathy " + kind,
        filters={"school": ["in", ids]},
        pluck="name",
        limit_page_length=0,
    )
    return [frappe.get_doc("Sarathy " + kind, name) for name in names]


def aggregate(actor):
    """Only safe display DTOs from schools this platform account may see."""
    identity.actor_membership(actor)
    identity.require(actor, "superAdmin")
    schools = (
        store.rows("School", is_demo=1) if actor.demo_account else store.rows("School")
    )
    school_names = {school.name: school.title for school in schools}
    ids = list(school_names)

    def scope(doc):
        return {"schoolId": doc.school, "schoolName": school_names[doc.school]}

    users = []
    for member in _school_rows("User Membership", ids):
        user = frappe.get_doc("User", member.user)
        staff_status = frappe.db.get_value(
            "Sarathy Staff Profile",
            {"school": member.school, "user": member.user},
            "status",
        )
        users.append(
            {
                "id": store.external(user.name),
                "membershipId": member.name,
                **scope(member),
                "name": user.full_name,
                "email": user.email,
                "phone": user.mobile_no or "",
                "role": member.role,
                "active": bool(member.active and user.enabled),
                "status": staff_status
                or ("Active" if member.active and user.enabled else "Inactive"),
                "contactVerified": bool(user.custom_sarathy_contact_verified),
                "isDemo": bool(user.custom_sarathy_demo),
            }
        )
    vehicles = []
    vehicle_names = {}
    for vehicle in _school_rows("Vehicle", ids):
        details = store.loads(vehicle.data_json)
        vehicle_names[vehicle.name] = vehicle.registration
        vehicles.append(
            {
                "id": vehicle.name,
                **scope(vehicle),
                "registration": vehicle.registration,
                "name": details.get("name", "School bus"),
                "model": details.get("model", ""),
                "manufacturer": details.get("manufacturer", ""),
                "capacity": details.get("seats", 0),
                "status": vehicle.status,
                "approved": bool(vehicle.approved),
            }
        )
    documents = [
        {
            "id": document.name,
            **scope(document),
            "name": document.document_name,
            "number": document.number or "",
            "vehicleId": document.vehicle,
            "vehicleRegistration": vehicle_names.get(document.vehicle, ""),
            "status": document.status,
            "expiry": store.iso(document.expiry),
            "version": document.version,
            "hasFile": bool(document.file),
            "uploadedBy": store.title(document.uploaded_by)
            if document.uploaded_by
            else "",
            "reviewedBy": store.title(document.reviewed_by)
            if document.reviewed_by
            else "",
        }
        for document in _school_rows("Document", ids)
    ]
    routes = [
        {**store.route_view(route), **scope(route)}
        for route in _school_rows("Route", ids)
    ]
    route_names = {route["id"]: route["name"] for route in routes}
    trips = [
        {
            **store.trip_view(trip),
            **scope(trip),
            "routeName": route_names.get(trip.route, ""),
            "vehicleRegistration": vehicle_names.get(trip.vehicle, ""),
            "driverName": store.title(trip.driver),
            "attendantName": store.title(trip.attendant),
        }
        for trip in _school_rows("Trip", ids)
    ]
    tracking = []
    from .tracking import _sample_view, _stale_seconds

    for item in trips:
        if item["status"] not in store.ACTIVE:
            continue
        samples = frappe.get_all(
            "Sarathy Location Sample",
            filters={"trip": item["id"], "school": item["schoolId"]},
            fields=["name"],
            order_by="captured_at desc, received_at desc",
            limit_page_length=1,
        )
        if not samples:
            continue
        sample = store.get("Location Sample", samples[0].name)
        age = max(0, (store.now() - sample.captured_at).total_seconds())
        stale = age > _stale_seconds()
        tracking.append(
            {
                "tripId": item["id"],
                "schoolId": item["schoolId"],
                "status": item["status"],
                "stale": stale,
                "connection": "stale" if stale else "live",
                "ageSeconds": round(age),
                "isSimulated": sample.source == "demo",
                **_sample_view(sample),
            }
        )
    audit = [
        {
            "id": event.name,
            **scope(event),
            "action": event.action,
            "recordId": event.record_id,
            "actor": store.title(event.actor),
            "detail": "Student/guardian details remain in the school's private workspace."
            if event.action in {"student.save", "guardian.invite", "guardian.link"}
            else event.detail or "",
            "time": store.iso(event.time),
        }
        for event in _school_rows("Audit Event", ids)
    ]
    audit.sort(key=lambda event: event["time"] or "", reverse=True)
    notifications = [
        {
            "id": notice.name,
            **scope(notice),
            "title": notice.title,
            "message": notice.message,
            "time": store.iso(notice.time),
            "read": bool(
                frappe.db.exists(
                    "Sarathy Notification Read",
                    {"notification": notice.name, "user": actor.user_id},
                )
            ),
        }
        for notice in _school_rows("Notification", ids)
        if not notice.user or notice.user == actor.user_id
    ]
    notifications.sort(key=lambda notice: notice["time"] or "", reverse=True)
    school_dtos = [
        {
            "id": school.name,
            "name": school.title,
            "status": school.status,
            "isDemo": bool(school.is_demo),
            "timezone": school.timezone,
            "revision": school.revision,
            **{
                key: value
                for key, value in store.loads(school.settings_json).items()
                if key in {"city", "address", "phone", "email", "contact", "onboarded"}
            },
            "userCount": sum(user["schoolId"] == school.name for user in users),
            "vehicleCount": sum(
                vehicle["schoolId"] == school.name for vehicle in vehicles
            ),
            "tripCount": sum(trip["schoolId"] == school.name for trip in trips),
        }
        for school in schools
    ]
    return {
        "user": identity.user_view(actor),
        "schools": school_dtos,
        "users": users,
        "vehicles": vehicles,
        "documents": documents,
        "trips": trips,
        "routes": routes,
        "tracking": tracking,
        "audit": audit[:500],
        "notifications": notifications[:200],
        "stats": {
            "schoolCount": len(schools),
            "activeSchools": sum(school.status == "Active" for school in schools),
            "pendingSchools": sum(
                school.status in {"Invited", "Onboarding Complete"}
                for school in schools
            ),
            "suspendedSchools": sum(school.status == "Suspended" for school in schools),
            "userCount": len({user["id"] for user in users}),
            "vehicleCount": len(vehicles),
            "operationalVehicles": sum(
                vehicle["approved"] and vehicle["status"] == "Operational"
                for vehicle in vehicles
            ),
            "documentCount": len(documents),
            "pendingDocuments": sum(
                document["status"] == "Uploaded" for document in documents
            ),
            "tripCount": len(trips),
            "activeTrips": sum(trip["status"] in store.ACTIVE for trip in trips),
            "routeCount": len(routes),
        },
        "config": {
            "backend": "Frappe + ERPNext",
            "persistent": True,
            "demoAccount": actor.demo_account,
            "homeSchoolId": actor.school_id,
            "revision": store.school(actor).revision,
            "page": PAGE,
            "serverTime": store.iso(store.now()),
            "theme": "dark",
            "geoapifyConfigured": bool(frappe.conf.get("geoapify_api_key")),
            "emailConfigured": bool(
                frappe.db.exists("Email Account", {"enable_outgoing": 1})
            ),
            "locationUpdateSeconds": int(
                frappe.conf.get("sarathy_location_update_seconds", 10)
            ),
        },
    }


@frappe.whitelist(allow_guest=True, methods=["GET", "POST"])
def data():
    try:
        return aggregate(_actor())
    except identity.ApiError as exc:
        return _error(exc)


@frappe.whitelist(allow_guest=True, methods=["POST"])
def action(name, payload=None, idempotencyKey=None, expectedVersion=None):
    try:
        actor = _actor()
        if name not in ALLOWED_ACTIONS:
            store.fail(403, "This platform action is not permitted.")
        payload = json.loads(payload) if isinstance(payload, str) else payload
        if not isinstance(payload, dict):
            store.fail(422, "Send an object containing the action fields.")
        body = {"name": name, "payload": payload, "idempotencyKey": idempotencyKey}
        if expectedVersion is not None:
            if (
                isinstance(expectedVersion, str)
                and expectedVersion.isascii()
                and expectedVersion.isdigit()
            ):
                expectedVersion = int(expectedVersion)
            if type(expectedVersion) is not int or expectedVersion < 1:
                store.fail(422, "Use the current school revision.")
            body["expectedVersion"] = expectedVersion
        from .commands import execute

        result = execute(actor, body)
        return {
            key: result[key]
            for key in ("result", "revision", "replayed")
            if key in result
        } | {"data": aggregate(actor)}
    except identity.ApiError as exc:
        return _error(exc)
    except (TypeError, ValueError):
        return _error(identity.ApiError(422, "Check the action fields and try again."))


def boot_session(bootinfo):
    """Use Sarathy onboarding for this role; retain ERP's own setup for ERP admins.

    A fresh ERPNext site routes every System User to its accounting setup wizard.
    Our restricted platform role cannot access that wizard and does not use those
    business modules. Adjust only this user's Desk boot routing; do not mark the
    ERP accounting installation configured or grant any extra permissions.
    """
    user = frappe.session.user
    if user in {"Guest", "Administrator"} or ROLE not in frappe.get_roles(user):
        return
    if not _members(user):
        return
    bootinfo.setdefault("sysdefaults", frappe._dict())["setup_complete"] = True
