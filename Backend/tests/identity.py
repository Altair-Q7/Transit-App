import secrets
from types import SimpleNamespace
from datetime import timedelta
import frappe
from werkzeug.test import EnvironBuilder
from werkzeug.wrappers import Request
from frappe.utils.password import update_password
from sarathy.services import identity as i

frappe.init(site="sarathy.local")
frappe.connect()
frappe.set_user("Administrator")
frappe.in_test = True
suffix = secrets.token_hex(5)
frappe.local.request_ip = "identity-qa-" + suffix
made_users = []
made_schools = []
passed = []


def school(status="Active"):
    d = frappe.get_doc(
        {
            "doctype": i.SCHOOL,
            "title": "Identity QA " + suffix,
            "status": status,
            "is_demo": 1,
            "timezone": "Asia/Kolkata",
            "settings_json": "{}",
            "revision": 1,
        }
    ).insert(ignore_permissions=True)
    made_schools.append(d.name)
    return d


def user(tag, verified=True):
    email = f"qa-{suffix}-{tag}@identity-test.invalid"
    d = frappe.get_doc(
        {
            "doctype": "User",
            "email": email,
            "first_name": "QA " + tag,
            "enabled": 1,
            "user_type": "Website User",
            "send_welcome_email": 0,
            "custom_sarathy_id": "qa-" + suffix + "-" + tag,
            "custom_sarathy_demo": 1,
            "custom_sarathy_contact_verified": int(verified),
        }
    ).insert(ignore_permissions=True)
    update_password(d.name, "Sarathy@123")
    made_users.append(d.name)
    return d


def member(u, s, role, active=1, primary=0):
    return frappe.get_doc(
        {
            "doctype": i.MEMBERSHIP,
            "school": s.name,
            "user": u.name,
            "role": role,
            "active": active,
            "is_primary": primary,
        }
    ).insert(ignore_permissions=True)


def token_request(token, path="/api/method/sarathy.api.dispatch"):
    frappe.local.request = Request(
        EnvironBuilder(
            path=path, headers={"Authorization": "Bearer " + token}
        ).get_environ()
    )


def expect(status, fn):
    try:
        fn()
    except i.ApiError as e:
        assert e.status == status, (e.status, e.detail, status)
    else:
        raise AssertionError("Expected " + str(status))


try:
    s = school()
    a = user("admin")
    d = user("driver")
    am = member(a, s, "schoolAdmin")
    dm = member(d, s, "driver")
    frappe.db.commit()
    login = i.login({"contact": a.email.upper(), "password": "Sarathy@123"})
    assert login["mfaRequired"] and login["demoCode"] == "246810"
    expect(
        400, lambda: i.verify({"challengeId": login["challengeId"], "code": "000000"})
    )
    bundle = i.verify({"challengeId": login["challengeId"], "code": "246810"})
    frappe.db.commit()
    assert (
        bundle["user"]["id"] == a.custom_sarathy_id
        and bundle["user"]["role"] == "schoolAdmin"
    )
    token_request(bundle["accessToken"])
    actor = i.authenticate()
    assert actor.user_id == a.name and actor.school_id == s.name
    passed.append("MFA, wrong OTP persistence, stable DTO and scoped bearer")
    new = i.refresh({"refreshToken": bundle["refreshToken"]})
    frappe.db.commit()
    expect(401, lambda: i.refresh({"refreshToken": bundle["refreshToken"]}))
    token_request(bundle["accessToken"])
    expect(401, i.authenticate)
    token_request(new["accessToken"])
    assert i.authenticate().user_id == a.name
    passed.append("atomic refresh rotation and old access/refresh rejection")
    own = i.login({"contact": d.email, "password": "Sarathy@123"})
    frappe.db.commit()
    assert not own.get("mfaRequired")
    token_request(own["accessToken"])
    assert i.authenticate().role == "driver"
    frappe.db.set_value(i.MEMBERSHIP, dm.name, "active", 0)
    frappe.db.commit()
    expect(403, i.authenticate)
    frappe.db.set_value(i.MEMBERSHIP, dm.name, "active", 1)
    frappe.db.commit()
    passed.append("driver password login and immediate membership revocation")
    recovery = i.recovery({"contact": a.email})
    frappe.db.commit()
    expect(
        400,
        lambda: i.verify({"challengeId": recovery["challengeId"], "code": "246810"}),
    )
    i.reset(
        {
            "challengeId": recovery["challengeId"],
            "code": "246810",
            "password": "Changed@123",
        }
    )
    frappe.db.commit()
    token_request(new["accessToken"])
    expect(401, i.authenticate)
    passed.append("purpose-bound recovery and revocation of existing sessions")
    # Persistence is checked across a deliberate rollback of the request transaction.
    ratekey = "qa-" + suffix
    i._throttle("qa", ratekey, 2)
    i._throttle("qa", ratekey, 2)
    expect(429, lambda: i._throttle("qa", ratekey, 2))
    frappe.db.rollback()
    assert (
        frappe.db.get_value(
            i.RATE_LIMIT, {"key": i._digest("rate|qa|" + ratekey)}, "attempts"
        )
        == 3
    )
    passed.append("persisted fixed-window limit survives rollback")
    first = school("Invited")
    initial = user("initial", False)
    im = member(initial, first, "schoolAdmin", 0, 1)
    raw = secrets.token_urlsafe(32)
    inv = frappe.get_doc(
        {
            "doctype": i.INVITATION,
            "school": first.name,
            "user": initial.name,
            "membership": im.name,
            "token_hash": i._digest(raw),
            "expires_at": i._now() + timedelta(hours=1),
            "accepted": 0,
        }
    ).insert(ignore_permissions=True)
    frappe.db.commit()
    ch = i.invite_verify({"token": raw, "contact": initial.email})
    frappe.db.commit()
    i.invite_accept(
        {
            "token": raw,
            "contact": initial.email,
            "challengeId": ch["challengeId"],
            "code": "246810",
            "password": "Sarathy@123",
        }
    )
    frappe.db.commit()
    assert frappe.db.get_value(i.MEMBERSHIP, im.name, "active") == 1
    assert (
        frappe.db.get_value("User", initial.name, "custom_sarathy_contact_verified")
        == 1
    )
    assert frappe.db.get_value(i.SCHOOL, first.name, "status") == "Invited"
    passed.append("initial primary invitation activates account but not school")
    extra = user("additional", False)
    em = member(extra, s, "schoolAdmin", 0, 0)
    raw2 = secrets.token_urlsafe(32)
    frappe.get_doc(
        {
            "doctype": i.INVITATION,
            "school": s.name,
            "user": extra.name,
            "membership": em.name,
            "token_hash": i._digest(raw2),
            "expires_at": i._now() + timedelta(hours=1),
            "accepted": 0,
        }
    ).insert(ignore_permissions=True)
    frappe.db.commit()
    ch2 = i.invite_verify({"token": raw2, "contact": extra.email})
    frappe.db.commit()
    i.invite_accept(
        {
            "token": raw2,
            "contact": extra.email,
            "challengeId": ch2["challengeId"],
            "code": "246810",
            "password": "Sarathy@123",
        }
    )
    frappe.db.commit()
    assert frappe.db.get_value(i.MEMBERSHIP, em.name, "active") == 0
    passed.append("additional administrator remains pending independent activation")
    print("PASS", len(passed), "identity groups")
    for result in passed:
        print(" -", result)
finally:
    frappe.db.rollback()
    frappe.set_user("Administrator")
    # Delete only records created by this isolated UUID test, never existing demo data.
    for dt in [
        i.SESSION,
        i.CHALLENGE,
        i.INVITATION,
        "Sarathy Audit Event",
        i.MEMBERSHIP,
    ]:
        for school_id in made_schools:
            frappe.db.delete(dt, {"school": school_id})
    for name in made_users:
        frappe.delete_doc("User", name, force=True, ignore_permissions=True)
    for name in made_schools:
        frappe.delete_doc(i.SCHOOL, name, force=True, ignore_permissions=True)
    frappe.db.delete(i.RATE_LIMIT, {"key": i._digest("rate|qa|qa-" + suffix)})
    frappe.db.commit()
    frappe.destroy()
