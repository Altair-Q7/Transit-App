"""Actual Frappe/MariaDB Desk authorization tests using disposable UUID schools."""

from datetime import timedelta
import json
import os
import re
import secrets
import time
import http.cookiejar
import urllib.error
import urllib.parse
import urllib.request

import frappe
from werkzeug.test import EnvironBuilder
from werkzeug.wrappers import Request
from frappe.utils.password import update_password

from sarathy.services import (
    identity as identity,
    native_boundary,
    platform_desk as desk,
    store,
)

frappe.init(site="sarathy.local")
frappe.connect()
frappe.set_user("Administrator")
frappe.in_test = True
frappe.flags.in_test = True
prefix = "qa-desk-" + secrets.token_hex(6)
frappe.local.request_ip = prefix
schools, users, groups = [], [], []
actors = []
password = secrets.token_urlsafe(24) + "!7"


def school(label, demo=True):
    doc = store.insert(
        "School",
        name=prefix + "-" + label,
        title="Desk QA " + label,
        is_demo=int(demo),
        status="Active",
        timezone="Asia/Kolkata",
        revision=1,
        settings_json=store.dumps({"onboarded": True}),
    )
    schools.append(doc.name)
    return doc


def account(label, home, role, demo=True):
    email = prefix + "-" + label + "@desk-test.invalid"
    user = frappe.get_doc(
        {
            "doctype": "User",
            "email": email,
            "first_name": "Desk QA " + label,
            "user_type": "Website User",
            "send_welcome_email": 0,
            "enabled": 1,
            "custom_sarathy_id": prefix + "-" + label,
            "custom_sarathy_demo": int(demo),
            "custom_sarathy_contact_verified": 1,
        }
    ).insert(ignore_permissions=True)
    users.append(user.name)
    update_password(user.name, password)
    member = store.insert(
        "User Membership", school=home.name, user=user.name, role=role, active=1
    )
    return user, member


def native(user):
    frappe.set_user(user.name if hasattr(user, "name") else user)
    frappe.local.response = frappe._dict()
    if hasattr(frappe.local, "sarathy_actor"):
        del frappe.local.sarathy_actor
    frappe.local.request = Request(
        EnvironBuilder(
            path="/api/method/sarathy.services.platform_desk.request_code"
        ).get_environ()
    )


def bearer(token):
    frappe.local.response = frappe._dict()
    if hasattr(frappe.local, "sarathy_actor"):
        del frappe.local.sarathy_actor
    frappe.local.form_dict = frappe._dict()
    frappe.local.request = Request(
        EnvironBuilder(
            path="/api/method/sarathy.services.platform_desk.data",
            headers={"Authorization": "Bearer " + token},
        ).get_environ()
    )
    identity.auth_hook()


def expect_response(status, function):
    frappe.local.response = frappe._dict()
    result = function()
    assert frappe.local.response.get("http_status_code") == status, (status, result)
    assert "detail" in result
    return result


def command(token, name, payload, key=None, version=None):
    bearer(token)
    return desk.action(name, payload, key or secrets.token_hex(12), version)


def boot_privacy_fixture(user):
    """No real accounting records are needed to prove boot redaction."""
    from sarathy import hooks

    private = "PRIVATE-ERP-DATA"

    def run_boot_hooks(bootinfo):
        for hook in hooks.boot_session:
            frappe.get_attr(hook)(bootinfo)

    def payload():
        return frappe._dict(
            sysdefaults=frappe._dict(setup_complete=False, company=private),
            user=frappe._dict(defaults=frappe._dict(company=private)),
            user_info={
                user.name: {"fullname": "Own QA user"},
                "other@private.invalid": {"fullname": private},
            },
            docs=[
                {
                    "doctype": ":Company",
                    "name": private,
                    "default_bank_account": private,
                },
                {"doctype": "DocType", "name": "Page"},
            ],
            customer_count=123,
            current_fiscal_year=private,
            letter_heads={private: {"header": private}},
            email_accounts=[{"email_id": private}],
            all_accounts=private,
        )

    native(user)
    scoped = payload()
    run_boot_hooks(scoped)
    assert private not in json.dumps(scoped)
    assert set(scoped.get("user_info", {})) <= {user.name}
    assert any(doc.get("name") == "Page" for doc in scoped["docs"])
    native("Administrator")
    original = payload()
    before = json.dumps(original, sort_keys=True)
    run_boot_hooks(original)
    assert json.dumps(original, sort_keys=True) == before


def boundary_checks(user):
    """Malformed selectors fail closed before reaching Frappe's dispatcher."""
    for body in [
        {"cmd": ["frappe.ping"]},
        {"cmd": {"method": "frappe.ping"}},
        {"cmd": 1},
        {"cmd": "frappe.desk.desk_page.getpage", "name": ["sarathy-platform"]},
    ]:
        native(user)
        frappe.local.form_dict = frappe._dict(body)
        try:
            native_boundary.guard()
        except frappe.PermissionError:
            pass
        else:
            raise AssertionError("A malformed native RPC selector passed the boundary")
    native("Administrator")
    frappe.local.form_dict = frappe._dict(cmd="frappe.ping")
    native_boundary.guard()
    assert frappe.ping() == "pong"
    frappe.local.form_dict = frappe._dict()


def http_checks(base, platform_user, manager_user, vehicle):
    """Optional real HTTP proof when the native backend is listening.

    Set SARATHY_DESK_HTTP_BASE=http://127.0.0.1:8000 inside the backend container.
    Tokens/cookies/passwords remain in memory and are never printed.
    """
    cookies = http.cookiejar.CookieJar()
    browser = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cookies))
    public = urllib.request.build_opener()
    rpc = "/api/method/sarathy.api.dispatch"

    def request(
        client,
        path,
        body=None,
        *,
        csrf=None,
        token=None,
        form=False,
        expected=200,
        raw=False,
    ):
        headers = {
            "Host": "sarathy.local",
            "Accept": "text/html" if raw else "application/json",
        }
        if csrf:
            headers["X-Frappe-CSRF-Token"] = csrf
        if token:
            headers["Authorization"] = "Bearer " + token
        data = None
        if body is not None:
            headers["Content-Type"] = (
                "application/x-www-form-urlencoded" if form else "application/json"
            )
            data = (urllib.parse.urlencode(body) if form else json.dumps(body)).encode()
        try:
            with client.open(
                urllib.request.Request(base + path, data=data, headers=headers),
                timeout=30,
            ) as response:
                status, content = response.status, response.read()
        except urllib.error.HTTPError as error:
            status, content = error.code, error.read()
        assert status == expected, (path, status, expected)
        if raw:
            return content.decode()
        result = json.loads(content)
        return result.get("message", result)

    def denied_command_conflicts(client, email, csrf=None, token=None):
        # Ping needs no data permission: an unfixed guard returns 200/pong,
        # rather than accidentally passing through another native permission check.
        paths = [rpc]
        if not token:
            paths.append("/api/v1/method/sarathy.api.map_style")
        for path in paths:
            for form in [False, True]:
                denied = request(
                    client,
                    path,
                    {"cmd": "frappe.ping"},
                    csrf=csrf,
                    token=token,
                    form=form,
                    expected=403,
                )
                assert "school-scoped Sarathy application endpoints" in json.dumps(
                    denied
                )
            denied = request(
                client,
                path + "?cmd=frappe.ping",
                token=token,
                expected=403,
            )
            assert "school-scoped Sarathy application endpoints" in json.dumps(denied)
            denied = request(
                client,
                path,
                {"cmd": "frappe.desk.desk_page.getpage", "name": "Workspaces"},
                csrf=csrf,
                token=token,
                expected=403,
            )
            assert "limited to the Sarathy platform workspace" in json.dumps(denied)
        # An allowed effective command still works even when the URL names ping.
        if not token:
            assert request(
                client,
                "/api/method/frappe.ping",
                {"cmd": "frappe.auth.get_logged_user"},
                csrf=csrf,
            ) == email
            style = request(client, "/api/v1/method/sarathy.api.map_style/ignored")
            assert style["version"] == 8
            for empty in [None, "", False, 0, [], {}]:
                assert request(
                    client,
                    "/api/method/frappe.auth.get_logged_user",
                    {"cmd": empty},
                    csrf=csrf,
                ) == email
            for path in [
                "/api/v2/method/frappe.auth.get_logged_user",
                "/api/v2/method/sarathy.api.map_style",
            ]:
                request(client, path, expected=403)
                request(
                    client,
                    path,
                    {"cmd": "frappe.auth.get_logged_user"},
                    csrf=csrf,
                    expected=403,
                )

    login = request(
        browser,
        "/api/method/login",
        {"usr": platform_user.name, "pwd": password},
        form=True,
    )
    assert login == "Logged In"
    html = request(browser, "/desk/sarathy-platform", raw=True)
    csrf = re.search(r'frappe\.csrf_token\s*=\s*["\']([^"\']+)', html)
    assert csrf, "Native Desk HTML did not provide its CSRF token"
    csrf = csrf.group(1)
    api = "/api/method/sarathy.services.platform_desk."
    request(browser, api + "data", expected=401)
    issued = request(browser, api + "request_code", {}, csrf=csrf)
    elevated = request(
        browser,
        api + "verify_code",
        {"challengeId": issued["challengeId"], "code": issued["demoCode"]},
        csrf=csrf,
    )
    platform = request(browser, api + "data", token=elevated["accessToken"])
    assert platform["user"]["email"] == platform_user.email
    assert platform["user"]["role"] == "superAdmin"
    denied_command_conflicts(browser, platform_user.email, csrf=csrf)
    denied_command_conflicts(
        public, platform_user.email, token=elevated["accessToken"]
    )
    for doctype in ["Sales Invoice", "Sarathy School", "Contact", "Address", "User"]:
        path = "/api/resource/" + urllib.parse.quote(doctype, safe="")
        request(browser, path + "?limit_page_length=1", expected=403)
    request(browser, "/api/v2/document/User", expected=403)
    request(
        browser,
        "/api/method/frappe.client.get_list",
        {"doctype": "User", "fields": ["name"]},
        csrf=csrf,
        expected=403,
    )
    request(
        browser,
        "/",
        {"cmd": "frappe.client.get_list", "doctype": "User", "fields": ["name"]},
        csrf=csrf,
        expected=403,
    )
    groups.append(
        "real HTTP native password login, CSRF-protected MFA, elevated aggregate and ERP/raw DocType denial"
    )

    website = urllib.request.build_opener(
        urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar())
    )
    assert (
        request(
            website,
            "/api/method/login",
            {"usr": manager_user.email, "pwd": password},
            form=True,
        )
        in {"Logged In", "No App"}
    )
    for doctype in ["Contact", "Address", "User"]:
        request(
            website, "/api/resource/" + doctype + "?limit_page_length=1", expected=403
        )
    # A new Website User session has not loaded Desk or generated a CSRF token.
    # Check the boundary's own error text above, so CSRF rejection cannot pass it.
    denied_command_conflicts(website, manager_user.email)
    groups.append(
        "Website User native cookies cannot bypass Sarathy school scope through core directories"
    )
    groups.append(
        "JSON/form/query cmd conflicts and effective getpage checks reject platform, school and bearer bypasses"
    )
    guest_email = prefix + "-guest-signup@desk-test.invalid"
    users.append(guest_email)
    signup_methods = ["frappe.core.doctype.user.user.sign_up", "signup", "sign_up"]
    signup_paths = [
        prefix + method
        for prefix in ["/api/method/", "/api/v1/method/", "/api/v2/method/"]
        for method in signup_methods
    ] + ["/api/v2/method/User/sign_up"]
    signup_body = {
        "email": guest_email,
        "full_name": "UUID QA Guest",
        "redirect_to": "",
    }
    for path in signup_paths:
        denied = request(
            public,
            path,
            signup_body,
            expected=403,
        )
        assert "Accounts are created through school invitations" in json.dumps(denied)
    for path in ["/", rpc]:
        denied = request(
            public,
            path,
            {**signup_body, "cmd": signup_methods[0]},
            expected=403,
        )
        assert "Accounts are created through school invitations" in json.dumps(denied)
    assert not frappe.db.exists("User", guest_email)
    groups.append(
        "managed-site legacy/v1/v2 signup and controller aliases are denied without creating an account"
    )

    login = request(
        public,
        rpc,
        {
            "path": "/auth/login",
            "method": "POST",
            "body": {"contact": manager_user.email, "password": password},
        },
    )
    verified = request(
        public,
        rpc,
        {
            "path": "/auth/verify",
            "method": "POST",
            "body": {"challengeId": login["challengeId"], "code": login["demoCode"]},
        },
    )
    denied_command_conflicts(public, manager_user.email, token=verified["accessToken"])
    submitted = request(
        public,
        rpc,
        {
            "path": "/commands",
            "method": "POST",
            "body": {
                "name": "vehicle.document.submit",
                "idempotencyKey": secrets.token_hex(12),
                "payload": {
                    "vehicleId": vehicle.name,
                    "type": "Insurance",
                    "number": "FICTIONAL-HTTP-QA",
                    "expiry": (store.now().date() + timedelta(days=365)).isoformat(),
                    "demoAsset": True,
                },
            },
        },
        token=verified["accessToken"],
    )
    # HTTP commits on another connection; release this process's earlier read snapshot.
    frappe.db.rollback()
    uploaded = store.get("Document", submitted["result"]["id"])
    assert uploaded.file and uploaded.uploaded_by == manager_user.name
    assert frappe.db.exists(
        "File",
        {
            "attached_to_doctype": uploaded.doctype,
            "attached_to_name": uploaded.name,
            "is_private": 1,
        },
    )
    assert frappe.db.get_value("User", manager_user.name, "user_type") == "Website User"
    groups.append(
        "real Website User fleet-manager HTTP demo-document upload survives cross-owner byte deduplication"
    )


try:
    desk.ensure_configuration()
    configured_records = [("Role", desk.ROLE), ("Module Profile", desk.MODULE_PROFILE)]
    configuration_modified = {
        (doctype, name): frappe.db.get_value(doctype, name, "modified")
        for doctype, name in configured_records
    }
    assert all(configuration_modified.values())
    for _ in range(2):
        desk.ensure_configuration()
        assert {
            (doctype, name): frappe.db.get_value(doctype, name, "modified")
            for doctype, name in configured_records
        } == configuration_modified, "Repeated configuration rewrote an unchanged Role/Profile"
    groups.append(
        "repeated platform configuration leaves unchanged Role and Module Profile timestamps intact"
    )
    home = school("home")
    other = school("other-demo")
    real = school("real-school", False)
    super_user, super_member = account("platform", home, "superAdmin")
    second_super, second_member = account("second-platform", other, "superAdmin")
    real_super, real_member = account("real-platform", real, "superAdmin", False)
    admin, admin_member = account("school-admin", home, "schoolAdmin")
    driver, _ = account("driver", other, "driver")
    attendant, _ = account("attendant", other, "attendant")
    manager, _ = account("fleet-manager", other, "fleetManager")
    store.insert(
        "Staff Profile",
        school=other.name,
        user=manager.name,
        role="fleetManager",
        status="Verified",
    )
    # The live hooks may have been loaded before this new feature was installed.
    for user in [super_user, second_super, real_super, admin, driver, attendant]:
        desk.sync_user(user.name)
    frappe.db.commit()
    assert frappe.db.get_value("User", super_user.name, "user_type") == "System User"
    assert desk.ROLE in frappe.get_roles(super_user.name)
    assert "System Manager" not in frappe.get_roles(super_user.name)
    assert frappe.db.get_value("User", admin.name, "user_type") == "Website User"
    assert frappe.db.get_value("User", driver.name, "user_type") == "Website User"
    assert not frappe.has_permission("Sales Invoice", "read", user=super_user.name)
    assert not frappe.has_permission("Sarathy School", "read", user=super_user.name)
    assert frappe.db.get_value("Role", desk.ROLE, "desk_access") == 1
    assert (
        frappe.defaults.get_user_default("desktop:home_page", user=super_user.name)
        == desk.PAGE
    )
    groups.append(
        "only active platform members get the dedicated Desk role; no ERP or raw school DocType permission"
    )
    boot_privacy_fixture(super_user)
    groups.append(
        "platform boot omits company/account/directory data while ordinary ERP Administrator boot stays unchanged"
    )

    setup_before = frappe.is_setup_complete()
    native(super_user)
    boot = frappe._dict(sysdefaults=frappe._dict(setup_complete=False))
    desk.boot_session(boot)
    assert boot.sysdefaults.setup_complete is True
    native(admin)
    school_boot = frappe._dict(sysdefaults=frappe._dict(setup_complete=False))
    desk.boot_session(school_boot)
    assert school_boot.sysdefaults.setup_complete is False
    assert frappe.is_setup_complete() == setup_before
    native("Administrator")
    groups.append(
        "platform Desk skips unrelated ERP setup routing without modifying ERP setup state or school users"
    )
    boundary_checks(super_user)
    boundary_checks(manager)
    groups.append(
        "malformed native command/page selectors are denied and ordinary ERP Administrator RPC remains available"
    )

    http_base = os.environ.get("SARATHY_DESK_HTTP_BASE", "").rstrip("/")
    if http_base:
        http_vehicle = store.insert(
            "Vehicle",
            school=other.name,
            registration=prefix + "-http",
            status="Under Review",
            data_json="{}",
        )
        frappe.db.commit()
        http_checks(http_base, super_user, manager, http_vehicle)

    native(super_user)
    expect_response(401, desk.data)
    issued = desk.request_code()
    assert issued["mfaRequired"] and issued["demoCode"] == "246810"
    challenge_id = issued["challengeId"]
    expect_response(400, lambda: desk.verify_code(challenge_id, "000000"))
    native(second_super)
    expect_response(400, lambda: desk.verify_code(challenge_id, "246810"))
    assert not store.get("Challenge", challenge_id).consumed
    native(super_user)
    bundle = desk.verify_code(challenge_id, "246810")
    assert bundle["user"]["role"] == "superAdmin" and bundle.get("accessToken")
    expect_response(400, lambda: desk.verify_code(challenge_id, "246810"))
    groups.append(
        "native password session alone has no platform data; MFA is single-use and bound to the native user"
    )

    native(admin)
    expect_response(403, desk.request_code)
    groups.append("school administrators cannot use platform Desk MFA endpoints")

    frappe.set_user("Administrator")
    route = store.insert(
        "Route",
        school=other.name,
        title="Other school QA route",
        code="DESK-QA",
        stops=[
            {
                "stop_name": "QA first",
                "time": "07:00",
                "latitude": 10.01,
                "longitude": 76.34,
            },
            {
                "stop_name": "QA school",
                "time": "07:30",
                "latitude": 10.02,
                "longitude": 76.35,
            },
        ],
    )
    vehicle = store.insert(
        "Vehicle",
        school=other.name,
        registration=prefix,
        approved=0,
        status="Under Review",
        data_json=store.dumps({"name": "QA display bus", "seats": 40}),
    )
    document = store.insert(
        "Document",
        school=other.name,
        vehicle=vehicle.name,
        document_name="Insurance",
        number="FICTIONAL-QA",
        status="Uploaded",
        expiry=store.now().date() + timedelta(days=20),
    )
    store.insert(
        "Audit Event",
        school=other.name,
        actor=admin.name,
        action="student.save",
        detail='{"admission":"DO-NOT-EXPOSE-QA","name":"Private QA child"}',
        time=store.now(),
    )
    qa_trip = store.insert(
        "Trip",
        school=other.name,
        vehicle=vehicle.name,
        route=route.name,
        driver=driver.name,
        attendant=attendant.name,
        title="Desk aggregate QA",
        start_time=store.now(),
        end_time=store.now() + timedelta(hours=1),
        status="scheduled",
    )
    frappe.db.commit()
    bearer(bundle["accessToken"])
    aggregate = desk.data()
    assert all(school["isDemo"] for school in aggregate["schools"])
    assert real.name not in {school["id"] for school in aggregate["schools"]}
    assert any(
        bus["id"] == vehicle.name and bus["schoolId"] == other.name
        for bus in aggregate["vehicles"]
    )
    assert any(doc["id"] == document.name for doc in aggregate["documents"])
    assert any(item["id"] == route.name for item in aggregate["routes"])
    text = json.dumps(aggregate)
    assert "DO-NOT-EXPOSE-QA" not in text and "Private QA child" not in text
    for private in [
        "access_hash",
        "refresh_hash",
        "code_hash",
        "sarathy_token_secret",
        "password",
    ]:
        assert private not in text
    groups.append(
        "platform aggregates multiple allowed schools while demo accounts exclude real tenants and audit hides child details"
    )

    # A platform map receives only real stored samples from authorised active trips.
    frappe.set_user("Administrator")
    driver_member = frappe.get_doc(
        "Sarathy User Membership",
        frappe.db.get_value(
            "Sarathy User Membership",
            {"user": driver.name, "school": other.name},
            "name",
        ),
    )
    identity._issue(frappe.get_doc("User", driver.name), driver_member)
    driver_session = frappe.db.get_value(
        "Sarathy Session", {"user": driver.name, "school": other.name}, "name"
    )
    device = store.insert(
        "Tracking Session",
        school=other.name,
        trip=qa_trip.name,
        user=driver.name,
        login=driver_session,
        device_hash="fictional-qa-device",
        source="demo",
        active=1,
        started_at=store.now() - timedelta(minutes=2),
    )
    store.insert(
        "Location Sample",
        school=other.name,
        trip=qa_trip.name,
        tracking_session=device.name,
        sample_id=prefix + "-sample",
        sequence=1,
        latitude=10.01,
        longitude=76.34,
        accuracy=10,
        source="demo",
        captured_at=store.now() - timedelta(minutes=1),
        received_at=store.now(),
        fingerprint="fictional-qa-fingerprint",
    )
    qa_trip.status = "active"
    store.save(qa_trip)
    frappe.db.commit()
    bearer(bundle["accessToken"])
    positions = desk.data()["tracking"]
    point = next(x for x in positions if x["tripId"] == qa_trip.name)
    assert point["isSimulated"] and point["stale"] and point["connection"] == "stale"
    assert all(x["schoolId"] != real.name for x in positions)
    frappe.set_user("Administrator")
    qa_trip.status = "completed"
    store.save(qa_trip)
    frappe.db.commit()
    bearer(bundle["accessToken"])
    assert qa_trip.name not in {x["tripId"] for x in desk.data()["tracking"]}
    groups.append(
        "platform map receives scoped active-trip samples with honest simulation/staleness; completed trips stop live markers"
    )

    real_bundle = identity._issue(frappe.get_doc("User", real_super.name), real_member)
    frappe.db.commit()
    bearer(real_bundle["accessToken"])
    assert real.name in {school["id"] for school in desk.data()["schools"]}
    bearer(bundle["accessToken"])
    expect_response(
        403,
        lambda: desk.action(
            "vehicle.approve", {"id": vehicle.name}, secrets.token_hex(12)
        ),
    )
    expect_response(
        404,
        lambda: desk.action(
            "school.suspend",
            {"id": real.name, "active": False, "reason": "QA denied"},
            secrets.token_hex(12),
        ),
    )
    groups.append(
        "real platform scope includes real schools; platform actions are allowlisted and demo target checks are enforced"
    )

    email = prefix + "-invited@desk-test.invalid"
    payload = {
        "name": "Desk QA invited school",
        "city": "QA city",
        "contact": "QA contact",
        "email": email,
    }
    key = secrets.token_hex(12)
    result = command(bundle["accessToken"], "school.invite", payload, key)
    new_school = result["result"]["id"]
    schools.append(new_school)
    users.append(email)
    assert store.get("School", new_school).is_demo
    replay = command(bundle["accessToken"], "school.invite", payload, key)
    assert replay["replayed"] and replay["result"]["id"] == new_school
    command(bundle["accessToken"], "school.onboarding", {"id": new_school})
    command(bundle["accessToken"], "school.activate", {"id": new_school})
    assert store.get("School", new_school).status == "Active"
    command(
        bundle["accessToken"],
        "school.suspend",
        {"id": new_school, "active": False, "reason": "UUID QA suspension"},
    )
    assert store.get("School", new_school).status == "Suspended"
    bearer(bundle["accessToken"])
    expect_response(
        409,
        lambda: desk.action(
            "school.activate", {"id": new_school}, secrets.token_hex(12), 999999
        ),
    )
    groups.append(
        "platform school lifecycle delegates transactional commands with canonical idempotency and version conflict rejection"
    )

    frappe.set_user("Administrator")
    super_member.reload()
    super_member.active = 0
    super_member.save(ignore_permissions=True)
    desk.sync_user(super_user.name)
    frappe.db.commit()
    assert desk.ROLE not in frappe.get_roles(super_user.name)
    assert frappe.db.get_value("User", super_user.name, "user_type") == "Website User"
    try:
        bearer(bundle["accessToken"])
    except frappe.AuthenticationError:
        pass
    else:
        raise AssertionError("A revoked platform member still authenticated")
    groups.append(
        "membership revocation removes managed Desk access and invalidates an elevated bearer immediately"
    )
finally:
    frappe.db.rollback()
    frappe.set_user("Administrator")
    for kind in [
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
        for school_id in schools:
            if kind == "Document":
                for document in store.rows("Document", school_id):
                    for file in frappe.get_all(
                        "File",
                        filters={
                            "attached_to_doctype": document.doctype,
                            "attached_to_name": document.name,
                        },
                        pluck="name",
                    ):
                        frappe.delete_doc(
                            "File", file, force=True, ignore_permissions=True
                        )
            frappe.db.delete("Sarathy " + kind, {"school": school_id})
    for school_id in schools:
        for route_id in frappe.get_all(
            "Sarathy Route", filters={"school": school_id}, pluck="name"
        ):
            frappe.delete_doc(
                "Sarathy Route", route_id, force=True, ignore_permissions=True
            )
    frappe.db.commit()
    for user in users:
        for attempt in range(4):
            try:
                for contact in frappe.get_all(
                    "Contact", filters={"user": user}, pluck="name"
                ):
                    frappe.delete_doc(
                        "Contact", contact, force=True, ignore_permissions=True
                    )
                if frappe.db.exists("User", user):
                    frappe.delete_doc("User", user, force=True, ignore_permissions=True)
                frappe.db.commit()
                break
            except frappe.QueryDeadlockError:
                frappe.db.rollback()
                if attempt == 3:
                    raise
                time.sleep(0.2 * (attempt + 1))
    for school_id in schools:
        frappe.delete_doc(
            "Sarathy School", school_id, force=True, ignore_permissions=True
        )
    frappe.db.commit()
    frappe.destroy()

print("PASS", len(groups), "platform Desk groups, including UUID-only cleanup")
for item in groups:
    print(" -", item)
