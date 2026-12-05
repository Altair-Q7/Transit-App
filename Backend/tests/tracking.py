import secrets
from datetime import timedelta
from dataclasses import replace
import frappe
from werkzeug.test import EnvironBuilder
from werkzeug.wrappers import Request
from frappe.utils.password import update_password
from sarathy.services import identity as i, tracking as g, store

frappe.init(site="sarathy.local")
frappe.connect()
frappe.set_user("Administrator")
frappe.in_test = True
suffix = secrets.token_hex(5)
schools = []
users = []
passed = []
frappe.local.request_ip = "tracking-qa-" + suffix


def create(short, **values):
    return store.insert(short, **values)


def school(demo=True):
    s = create(
        "School",
        title="Tracking QA " + suffix,
        is_demo=int(demo),
        status="Active",
        timezone="Asia/Kolkata",
        settings_json="{}",
    )
    schools.append(s.name)
    return s


def principal(s, tag, role):
    email = f"qa-{suffix}-{tag}@tracking-test.invalid"
    u = frappe.get_doc(
        {
            "doctype": "User",
            "email": email,
            "first_name": "QA " + tag,
            "user_type": "Website User",
            "send_welcome_email": 0,
            "enabled": 1,
            "custom_sarathy_id": "qa-" + suffix + "-" + tag,
            "custom_sarathy_contact_verified": 1,
            "custom_sarathy_demo": 0,
        }
    ).insert(ignore_permissions=True)
    users.append(u.name)
    update_password(u.name, "Sarathy@123")
    m = create("User Membership", school=s.name, user=u.name, role=role, active=1)
    if role in store.STAFF:
        create(
            "Staff Profile", school=s.name, user=u.name, role=role, status="Verified"
        )
    bundle = i._issue(u, m)
    name = frappe.db.get_value(
        i.SESSION, {"access_hash": i._digest(bundle["accessToken"])}, "name"
    )
    return u, i.Actor(u.name, role, s.name, bool(s.is_demo), name, False)


def assert_error(status, fn):
    try:
        fn()
    except i.ApiError as e:
        frappe.db.rollback()
        assert e.status == status, (e.status, e.detail, status)
    else:
        raise AssertionError("Expected " + str(status))


def upload(actor, t, session, samples):
    result = g.upload(actor, t.name, {"trackingSessionId": session, "samples": samples})
    frappe.db.commit()
    return result


def sample(tag, seq, seconds, **extra):
    return {
        "sampleId": "sample-" + suffix + "-" + tag,
        "sequence": seq,
        "capturedAt": store.iso(clock + timedelta(seconds=seconds)),
        "latitude": 9.98 + seq * 0.00001,
        "longitude": 76.29,
        "accuracy": 5,
        "source": "gps",
        **extra,
    }


try:
    s = school()
    d, da = principal(s, "driver", "driver")
    a, aa = principal(s, "attendant", "attendant")
    p, pa = principal(s, "parent", "parent")
    other, oa = principal(s, "other-driver", "driver")
    r = create(
        "Route",
        school=s.name,
        title="QA route",
        code="QA",
        stops=[
            {
                "stop_name": "First",
                "time": "08:00",
                "latitude": 9.98,
                "longitude": 76.29,
            },
            {
                "stop_name": "Second",
                "time": "08:10",
                "latitude": 9.981,
                "longitude": 76.291,
            },
        ],
    )
    v = create(
        "Vehicle",
        school=s.name,
        registration="QA-" + suffix,
        status="Operational",
        approved=1,
        data_json="{}",
    )
    t = create(
        "Trip",
        school=s.name,
        route=r.name,
        vehicle=v.name,
        driver=d.name,
        attendant=a.name,
        title="QA live trip",
        start_time=store.now() - timedelta(minutes=10),
        end_time=store.now() + timedelta(minutes=10),
        status="active",
        driver_confirmed=1,
        attendant_confirmed=1,
        location_mode="gps",
        notes_json="[]",
    )
    frappe.db.commit()
    assert_error(403, lambda: g.start(aa, t.name, {"deviceId": "attendant-device"}))
    assert_error(403, lambda: g.start(oa, t.name, {"deviceId": "unassigned-device"}))
    response = g.start(da, t.name, {"deviceId": "driver-device-A"})
    frappe.db.commit()
    sid = response["trackingSessionId"]
    assert response["updateSeconds"] == 10 and response["source"] == "gps"
    assert (
        g.start(da, t.name, {"deviceId": "driver-device-A"})["trackingSessionId"] == sid
    )
    frappe.db.commit()
    passed.append("assigned-driver only, idempotent device authorisation")
    clock = store.now()
    frappe.db.set_value(g.TRACKING, sid, "started_at", clock - timedelta(minutes=5))
    frappe.db.commit()
    s1 = sample("one", 1, -120)
    s3 = sample("three", 3, -100)
    result = upload(da, t, sid, [s3, s1])
    assert result["accepted"] == [s1["sampleId"], s3["sampleId"]]
    assert (
        result["tracking"]["stale"]
        and result["tracking"]["connection"] == "stale"
        and result["tracking"]["eta"] is None
    )
    s2 = sample("two", 2, -110)
    result = upload(da, t, sid, [s2])
    assert result["lastSample"]["sampleId"] == s3["sampleId"]
    s4 = sample("four", 4, -10, speed=0, heading=0)
    result = upload(da, t, sid, [s4])
    assert (
        not result["tracking"]["stale"] and result["tracking"]["connection"] == "live"
    )
    if frappe.get_meta(g.SAMPLE).has_field("speed_known"):
        assert (
            result["lastSample"]["speed"] == 0 and result["lastSample"]["heading"] == 0
        )
    passed.append(
        "capture-time freshness, delayed offline insertion and known zero speed"
    )
    duplicate = upload(da, t, sid, [s4])
    assert duplicate["duplicates"] == [s4["sampleId"]]
    conflict = upload(da, t, sid, [{**s4, "latitude": 9.981}])
    assert len(conflict["rejected"]) == 1
    duplicate_sequence = upload(da, t, sid, [sample("repeat-sequence", 4, -10)])
    assert len(duplicate_sequence["rejected"]) == 1
    passed.append("durable sample ID fingerprint and sequence idempotency")
    cases = [
        sample("future", 5, 120),
        sample("inaccurate", 5, -5, accuracy=501),
        sample("speed", 5, -5, speed=200),
        sample("teleport", 5, -5, latitude=51),
        sample("sequence-time", 6, -50),
        sample("wrong-source", 5, -5, source="demo"),
    ]
    for item in cases:
        result = upload(da, t, sid, [item])
        assert len(result["rejected"]) == 1, (item, result)
    passed.append(
        "future, accuracy, speed, impossible jump, source and chronology rejection"
    )
    for changes in [
        {"latitude": float("nan")},
        {"sequence": True},
        {"capturedAt": "2026-12-03T12:00:00"},
        {"source": {}},
        {"forgedRole": "superAdmin"},
    ]:
        assert_error(
            422,
            lambda changes=changes: g.upload(
                da,
                t.name,
                {
                    "trackingSessionId": sid,
                    "samples": [{**sample("bad-schema", 5, -5), **changes}],
                },
            ),
        )
    passed.append("strict nonfinite, boolean, timezone and unknown-field validation")
    response2 = g.start(da, t.name, {"deviceId": "driver-device-B"})
    frappe.db.commit()
    sid2 = response2["trackingSessionId"]
    assert sid2 != sid
    assert_error(
        403,
        lambda: g.upload(
            da,
            t.name,
            {"trackingSessionId": sid, "samples": [sample("old-device", 5, -1)]},
        ),
    )
    # A second login on the same driver account does not inherit the first login's tracking session.
    membership = frappe.get_doc(
        i.MEMBERSHIP,
        frappe.db.get_value(i.MEMBERSHIP, {"school": s.name, "user": d.name}, "name"),
    )
    bundle2 = i._issue(d, membership)
    new_login = frappe.db.get_value(
        i.SESSION, {"access_hash": i._digest(bundle2["accessToken"])}, "name"
    )
    frappe.db.commit()
    da2 = replace(da, session_id=new_login)
    assert_error(
        403,
        lambda: g.upload(
            da2,
            t.name,
            {"trackingSessionId": sid2, "samples": [sample("wrong-login", 5, -1)]},
        ),
    )
    passed.append("single-device handover and native-login binding")
    g.heartbeat(da)
    g.heartbeat(aa)
    frappe.db.commit()
    assert g.both_online(t)
    frappe.db.set_value(i.SESSION, aa.session_id, "revoked", 1)
    frappe.db.commit()
    assert not g.both_online(t)
    frappe.db.set_value(i.SESSION, aa.session_id, "revoked", 0)
    frappe.db.commit()
    passed.append("crew presence requires a live unrevoked authenticated session")
    assert_error(404, lambda: g.view(pa, t))
    student = create(
        "Student",
        school=s.name,
        title="QA child",
        class_name="1A",
        admission="QA-" + suffix,
        route=r.name,
        stop="First",
    )
    create(
        "Guardian Link",
        school=s.name,
        student=student.name,
        guardian=p.name,
        approved=1,
    )
    frappe.db.commit()
    assert g.view(pa, t)["tripId"] == t.name
    assert_error(403, lambda: g.history(pa, t.name))
    assert len(g.history(da, t.name)["samples"]) == 4
    passed.append(
        "approved guardian relationship, parent history privacy and crew history"
    )
    real = school(False)
    rd, rda = principal(real, "real-driver", "driver")
    ra, raa = principal(real, "real-attendant", "attendant")
    rr = create("Route", school=real.name, title="QA real route", code="QAR", stops=[])
    rv = create(
        "Vehicle",
        school=real.name,
        registration="QAR-" + suffix,
        status="Operational",
        approved=1,
        data_json="{}",
    )
    rt = create(
        "Trip",
        school=real.name,
        route=rr.name,
        vehicle=rv.name,
        driver=rd.name,
        attendant=ra.name,
        title="QA real trip",
        start_time=store.now(),
        end_time=store.now() + timedelta(hours=1),
        status="active",
        location_mode="gps",
        notes_json="[]",
    )
    frappe.db.commit()
    assert_error(
        403,
        lambda: g.start(
            replace(rda, is_demo=True),
            rt.name,
            {"deviceId": "real-driver-device", "source": "demo"},
        ),
    )
    assert_error(404, lambda: g.view(rda, t))
    passed.append("actual tenant demo isolation and cross-school tracking denial")
    frappe.db.set_value(
        "Sarathy Staff Profile",
        {"school": s.name, "user": d.name},
        "status",
        "Submitted",
    )
    frappe.db.commit()
    assert_error(403, lambda: g.view(da, t))
    frappe.db.set_value(
        "Sarathy Staff Profile",
        {"school": s.name, "user": d.name},
        "status",
        "Verified",
    )
    frappe.db.set_value("Sarathy Trip", t.name, "status", "completed")
    frappe.db.commit()
    assert_error(
        409,
        lambda: g.upload(
            da,
            t.name,
            {"trackingSessionId": sid2, "samples": [sample("after-end", 5, 0)]},
        ),
    )
    final = store.get("Trip", t.name)
    assert g.view(da, final)["connection"] == "completed"
    passed.append("unverified staff restriction and immutable completed-trip telemetry")
    print("PASS", len(passed), "tracking groups")
    for result in passed:
        print(" -", result)
finally:
    frappe.db.rollback()
    frappe.set_user("Administrator")
    for dt in [
        "Location Sample",
        "Tracking Session",
        "Crew Presence",
        "Guardian Link",
        "Student",
        "Audit Event",
        "Trip",
        "Vehicle",
        "Staff Profile",
        "Session",
        "User Membership",
    ]:
        for school_id in schools:
            frappe.db.delete("Sarathy " + dt, {"school": school_id})
    for school_id in schools:
        for name in frappe.get_all(
            "Sarathy Route", filters={"school": school_id}, pluck="name"
        ):
            frappe.delete_doc(
                "Sarathy Route", name, force=True, ignore_permissions=True
            )
    frappe.db.commit()
    for name in users:
        for attempt in range(3):
            try:
                for contact in frappe.get_all(
                    "Contact", filters={"user": name}, pluck="name"
                ):
                    frappe.delete_doc(
                        "Contact", contact, force=True, ignore_permissions=True
                    )
                frappe.delete_doc("User", name, force=True, ignore_permissions=True)
                frappe.db.commit()
                break
            except frappe.QueryDeadlockError:
                frappe.db.rollback()
                if attempt == 2:
                    raise
    for name in schools:
        frappe.delete_doc("Sarathy School", name, force=True, ignore_permissions=True)
    frappe.db.commit()
    frappe.destroy()
