"""Idempotent permanent demo. Never reset user edits, credentials or history."""

from pathlib import Path
from datetime import timedelta, datetime, time, timezone
from zoneinfo import ZoneInfo
import json
import frappe
from frappe.utils.password import update_password
from frappe.utils.file_manager import save_file
from .store import *

RESOURCES = Path(__file__).resolve().parents[1] / "resources"
DEMO = "SCH-DEMO-001"
COORDS = {
    "s11": (10.0123, 76.3371),
    "s12": (10.0155, 76.3480),
    "s13": (10.0176, 76.3624),
    "s14": (10.0213, 76.3692),
    "s21": (10.0265, 76.3074),
    "s22": (10.0051, 76.3062),
    "s23": (10.0117, 76.3443),
    "s24": (10.0213, 76.3692),
    "s31": (10.0471, 76.3308),
    "s32": (10.0402, 76.3432),
    "s33": (10.0289, 76.3545),
    "s34": (10.0213, 76.3692),
}


def seed_demo():
    if not frappe.conf.get("sarathy_demo_enabled"):
        return False
    lock = frappe.db.sql("SELECT GET_LOCK(%s,30)", ("sarathy-permanent-demo-seed",))[0][
        0
    ]
    if not lock:
        raise RuntimeError("Could not acquire permanent demo seed lock")
    try:
        if frappe.db.exists("Sarathy School", DEMO):
            return False
        fixture = json.loads((RESOURCES / "demo-scenario.json").read_text())
        old_user = frappe.session.user
        frappe.set_user("Administrator")
        s = insert(
            "School",
            name=DEMO,
            title=fixture["school"]["name"],
            is_demo=1,
            status="Active",
            timezone="Asia/Kolkata",
            revision=1,
            settings_json=dumps(
                {
                    **fixture["school"],
                    "onboarded": True,
                    "fictional": True,
                    "demoSeedVersion": 1,
                }
            ),
        )
        users = {a["id"]: a["email"] for a in fixture["accounts"]}
        for a in fixture["accounts"]:
            if frappe.db.exists("User", a["email"]):
                raise RuntimeError(
                    "Demo contact already exists outside the demo school; refusing to claim it."
                )
            u = frappe.get_doc(
                {
                    "doctype": "User",
                    "email": a["email"],
                    "first_name": a["name"],
                    "enabled": 1,
                    "user_type": "Website User",
                    "send_welcome_email": 0,
                    "mobile_no": a.get("phone", ""),
                    "custom_sarathy_id": a["id"],
                    "custom_sarathy_demo": 1,
                    "custom_sarathy_contact_verified": 1,
                }
            )
            u.insert(ignore_permissions=True)
            update_password(u.name, "Sarathy@123", logout_all_sessions=True)
            insert(
                "User Membership",
                school=DEMO,
                user=u.name,
                role=a["role"],
                active=1,
                is_primary=int(a["role"] == "schoolAdmin"),
            )
        for p in fixture["staff"]:
            insert(
                "Staff Profile",
                name=p["id"],
                school=DEMO,
                user=users[p["id"]],
                role=p["role"],
                status=p["status"].title(),
                identity_document="FICTIONAL-ID-" + p["id"],
                licence="DEMO-KL-" + p["id"] if p["role"] == "driver" else "",
                licence_expiry=p.get("licenceExpiry"),
                reason=p.get("restriction", ""),
            )
        for r in fixture["routes"]:
            insert(
                "Route",
                name=r["id"],
                school=DEMO,
                title=r["name"],
                code=r["code"],
                distance=str(r["distanceKm"]) + " km",
                stops=[
                    {
                        "stop_name": x["name"],
                        "time": x["time"],
                        "latitude": COORDS[x["id"]][0],
                        "longitude": COORDS[x["id"]][1],
                    }
                    for x in r["stops"]
                ],
            )
        for v in fixture["vehicles"]:
            insert(
                "Vehicle",
                name=v["id"],
                school=DEMO,
                registration=v["registration"],
                status="Operational" if v["approved"] else "Restricted",
                approved=int(v["approved"]),
                odometer=v["odometer"],
                data_json=dumps(
                    {
                        "name": v["name"],
                        "model": v["model"],
                        "seats": v["capacity"],
                        "driverId": v["driverId"],
                        "attendantId": v["attendantId"],
                        "photo": True,
                        "manufacturer": "Tata Motors",
                        "year": "2024",
                        "chassis": "FICTIONAL-CHASSIS-" + v["id"],
                        "engine": "FICTIONAL-ENGINE-" + v["id"],
                        "ownership": "School owned",
                        "stage": 4,
                        "fuelPercent": 72,
                    }
                ),
            )
        for c in fixture["children"]:
            r = next(r for r in fixture["routes"] if r["id"] == c["routeId"])
            stop = next(x["name"] for x in r["stops"] if x["id"] == c["stopId"])
            insert(
                "Student",
                name=c["id"],
                school=DEMO,
                title=c["name"],
                class_name=c["className"],
                admission=c["admissionNumber"],
                route=c["routeId"],
                stop=stop,
            )
            for p in c["parentIds"]:
                insert(
                    "Guardian Link",
                    school=DEMO,
                    student=c["id"],
                    guardian=users[p],
                    approved=1,
                )
        today = (
            now()
            .replace(tzinfo=timezone.utc)
            .astimezone(ZoneInfo("Asia/Kolkata"))
            .date()
        )
        for t in fixture["trips"]:
            date_ = today - timedelta(days=1) if t["status"] == "completed" else today
            at = lambda clock: (
                datetime.combine(
                    date_, time.fromisoformat(clock), ZoneInfo("Asia/Kolkata")
                )
                .astimezone(timezone.utc)
                .replace(tzinfo=None)
            )
            status = "scheduled" if t["status"] == "active" else t["status"]
            insert(
                "Trip",
                name=t["id"],
                school=DEMO,
                route=t["routeId"],
                vehicle=t["vehicleId"],
                driver=users[t["driverId"]],
                attendant=users[t["attendantId"]],
                title=t["title"],
                start_time=at(t["startTime"]),
                end_time=at(t["endTime"]),
                status=status,
                driver_confirmed=int(t["driverConfirmed"] and status == "completed"),
                attendant_confirmed=int(
                    t["attendantConfirmed"] and status == "completed"
                ),
                driver_completed=int(t["driverCompletion"]),
                attendant_completed=int(t["attendantCompletion"]),
                recurring=int(t.get("recurring", False)),
                notes_json="[]",
                route_snapshot_json=dumps(route_view(get("Route", t["routeId"])))
                if status == "completed"
                else None,
            )
        for v in fixture["vehicles"]:
            for name, filename in [
                ("Registration certificate", "registration.png"),
                ("Insurance", "insurance.png"),
                ("Fitness certificate", "fitness.png"),
            ]:
                d = insert(
                    "Document",
                    name="doc-" + v["id"] + "-" + filename[:-4],
                    school=DEMO,
                    vehicle=v["id"],
                    document_name=name,
                    number="FICTIONAL-" + v["id"] + "-" + filename[:-4],
                    expiry=today + timedelta(days=365)
                    if v["approved"]
                    else today - timedelta(days=3),
                    status="Uploaded",
                    version=1,
                    uploaded_by=users["manager-1"],
                    reviewed_by=users["admin-1"],
                )
                file = save_file(
                    "FICTIONAL-" + filename,
                    (RESOURCES / "demo-assets" / filename).read_bytes(),
                    d.doctype,
                    d.name,
                    is_private=1,
                )
                d.file = file.file_url
                d.status = "Verified" if v["approved"] else "Expired"
                save(d)
        insert(
            "Announcement",
            name="ann1",
            school=DEMO,
            title="Welcome to the permanent St. Carlos demo",
            message="This fictional school is a persistent testing environment. Changes and trip history are retained. Only the assigned Driver can start GPS sharing.",
            status="Published",
            history_json="[]",
            time=now(),
        )
        insert(
            "Notification",
            school=DEMO,
            title="Permanent demo workspace",
            message="St. Carlos data is stored in Frappe/MariaDB and retained across server restarts.",
            time=now(),
        )
        insert(
            "Audit Event",
            school=DEMO,
            action="Permanent demo school created",
            record_id=DEMO,
            detail="One-time seed. People, documents and school/stop coordinates are fictional. No GPS has been fabricated.",
            time=now(),
        )
        frappe.db.commit()
        frappe.set_user(old_user)
        return True
    finally:
        frappe.db.sql("SELECT RELEASE_LOCK(%s)", ("sarathy-permanent-demo-seed",))
