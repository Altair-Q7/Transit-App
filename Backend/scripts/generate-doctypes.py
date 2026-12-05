"""Development helper. Generated, reviewable DocType JSON is the shipped schema."""

from pathlib import Path
import json

ROOT = (
    Path(__file__).resolve().parents[1]
    / "frappe-bench-app/sarathy/sarathy/sarathy/doctype"
)
S = "Sarathy "


def field(name, type_="Data", options=None, **kw):
    f = {
        "fieldname": name,
        "label": name.replace("_", " ").title(),
        "fieldtype": type_,
        **kw,
    }
    if options:
        f["options"] = options
    if type_ == "Float":
        f["precision"] = "8"
    return f


F = field
school = F("school", "Link", S + "School", reqd=1, in_list_view=1)
user = F("user", "Link", "User", reqd=1)
jsonf = lambda key: F(key, "Long Text")
schemas = {
    "School": [
        F("title", reqd=1, in_list_view=1),
        F("is_demo", "Check"),
        F(
            "status",
            "Select",
            "Invited\nOnboarding Complete\nActive\nSuspended",
            default="Invited",
            reqd=1,
        ),
        F("timezone", default="Asia/Kolkata"),
        F("revision", "Int", default="1"),
        jsonf("settings_json"),
    ],
    "User Membership": [
        school,
        user,
        F(
            "role",
            "Select",
            "superAdmin\nschoolAdmin\nfleetManager\ndriver\nattendant\nparent",
            reqd=1,
        ),
        F("active", "Check", default="1"),
        F("is_primary", "Check"),
    ],
    "Staff Profile": [
        school,
        user,
        F("role", "Select", "fleetManager\ndriver\nattendant"),
        F(
            "status",
            "Select",
            "Not Submitted\nSubmitted\nUnder Review\nVerified\nRejected\nSuspended",
            default="Not Submitted",
        ),
        F("identity_document"),
        F("licence"),
        F("licence_expiry", "Date"),
        F("reason", "Small Text"),
    ],
    "Vehicle": [
        school,
        F("registration", reqd=1, in_list_view=1),
        F(
            "status",
            "Select",
            "Draft\nUnder Review\nOperational\nRestricted\nMaintenance",
            default="Draft",
        ),
        F("approved", "Check"),
        F("odometer", "Int"),
        jsonf("data_json"),
    ],
    "Document": [
        school,
        F("vehicle", "Link", S + "Vehicle"),
        F("staff", "Link", "User"),
        F("document_name", reqd=1),
        F("number"),
        F("expiry", "Date"),
        F(
            "status",
            "Select",
            "Uploaded\nVerified\nRejected\nExpired\nSuperseded",
            default="Uploaded",
        ),
        F("version", "Int", default="1"),
        F("file", "Attach"),
        F("uploaded_by", "Link", "User"),
        F("reviewed_by", "Link", "User"),
        F("reason", "Small Text"),
    ],
    "Route Stop": [
        F("stop_name", reqd=1, in_list_view=1),
        F("time"),
        F("latitude", "Float"),
        F("longitude", "Float"),
    ],
    "Route": [
        school,
        F("title", reqd=1, in_list_view=1),
        F("code"),
        F("distance"),
        F("stops", "Table", S + "Route Stop"),
        jsonf("geometry_json"),
    ],
    "Student": [
        school,
        F("title", reqd=1),
        F("class_name"),
        F("admission", reqd=1),
        F("route", "Link", S + "Route", reqd=1),
        F("stop"),
    ],
    "Guardian Link": [
        school,
        F("student", "Link", S + "Student", reqd=1),
        F("guardian", "Link", "User", reqd=1),
        F("approved", "Check"),
    ],
    "Trip": [
        school,
        F("route", "Link", S + "Route", reqd=1),
        F("vehicle", "Link", S + "Vehicle", reqd=1),
        F("driver", "Link", "User", reqd=1),
        F("attendant", "Link", "User", reqd=1),
        F("title", reqd=1),
        F("start_time", "Datetime", reqd=1),
        F("end_time", "Datetime", reqd=1),
        F(
            "status",
            "Select",
            "scheduled\nready\nactive\ninterrupted\ncompletionPending\ncompleted\ncancelled",
            default="scheduled",
            reqd=1,
        ),
        *[
            F(x, "Check")
            for x in [
                "driver_confirmed",
                "attendant_confirmed",
                "driver_completed",
                "attendant_completed",
                "recurring",
                "replacement_required",
            ]
        ],
        F("interruption_reason", "Small Text"),
        F("location_mode", "Select", "gps\ndemo", default="gps"),
        F("operational_status", default="On schedule"),
        F("delay_minutes", "Int"),
        jsonf("notes_json"),
        jsonf("route_snapshot_json"),
    ],
    "Incident": [
        school,
        F("trip", "Link", S + "Trip", reqd=1),
        F("incident_type"),
        F("description", "Long Text"),
        F("reporter", "Link", "User"),
        F("resolved", "Check"),
        F("resolution", "Long Text"),
        F("time", "Datetime"),
    ],
    "Maintenance": [
        school,
        F("vehicle", "Link", S + "Vehicle", reqd=1),
        F("title"),
        F("record_type"),
        F("description", "Long Text"),
        F("cost", "Currency"),
        F("complete", "Check"),
        F("date", "Datetime"),
    ],
    "Announcement": [
        school,
        F("route", "Link", S + "Route"),
        F("title"),
        F("message", "Long Text"),
        F("status", "Select", "Draft\nPublished\nWithdrawn"),
        jsonf("history_json"),
        F("time", "Datetime"),
    ],
    "Notification": [
        school,
        F("user", "Link", "User"),
        F("route", "Link", S + "Route"),
        F("title"),
        F("message", "Long Text"),
        F("time", "Datetime"),
    ],
    "Notification Read": [school, F("notification", "Link", S + "Notification"), user],
    "Audit Event": [
        school,
        F("actor", "Link", "User"),
        F("action"),
        F("record_id"),
        F("detail", "Long Text"),
        F("time", "Datetime"),
    ],
    "Command Receipt": [
        school,
        user,
        F("key", reqd=1),
        F("body_hash"),
        jsonf("result_json"),
    ],
    "Session": [
        school,
        user,
        F("membership", "Link", S + "User Membership"),
        F("access_hash", unique=1),
        F("refresh_hash", unique=1),
        F("expires_at", "Datetime"),
        F("access_expires_at", "Datetime"),
        F("revoked", "Check"),
    ],
    "Challenge": [
        school,
        user,
        F("membership", "Link", S + "User Membership"),
        F("purpose"),
        F("code_hash"),
        F("expires_at", "Datetime"),
        F("attempts", "Int"),
        F("consumed", "Check"),
    ],
    "Invitation": [
        school,
        user,
        F("membership", "Link", S + "User Membership"),
        F("token_hash", unique=1),
        F("expires_at", "Datetime"),
        F("accepted", "Check"),
        F("created_by", "Link", "User"),
    ],
    "Rate Limit": [
        F("key", unique=1),
        F("window_end", "Datetime"),
        F("attempts", "Int"),
    ],
    "Crew Presence": [school, user, F("last_seen", "Datetime")],
    "Tracking Session": [
        school,
        F("trip", "Link", S + "Trip"),
        user,
        F("login", "Link", S + "Session"),
        F("device_hash"),
        F("source", "Select", "gps\ndemo"),
        F("active", "Check"),
        F("started_at", "Datetime"),
    ],
    "Location Sample": [
        school,
        F("trip", "Link", S + "Trip"),
        F("sample_id"),
        F("tracking_session", "Link", S + "Tracking Session"),
        F("sequence", "Int"),
        F("latitude", "Float"),
        F("longitude", "Float"),
        F("accuracy", "Float"),
        F("speed", "Float"),
        F("speed_known", "Check"),
        F("heading", "Float"),
        F("heading_known", "Check"),
        F("source", "Select", "gps\ndemo"),
        F("captured_at", "Datetime"),
        F("received_at", "Datetime"),
        F("fingerprint"),
    ],
}
for short, fields in schemas.items():
    name = S + short
    slug = name.lower().replace(" ", "_")
    folder = ROOT / slug
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "__init__.py").touch()
    data = {
        "doctype": "DocType",
        "name": name,
        "module": "Sarathy",
        "engine": "InnoDB",
        "field_order": [f["fieldname"] for f in fields],
        "fields": fields,
        "permissions": []
        if short == "Route Stop"
        else [
            {
                "role": "System Manager",
                "read": 1,
                "write": 1,
                "create": 1,
                "report": 1,
                "export": 1,
            }
        ],
        "istable": int(short == "Route Stop"),
        "track_changes": int(
            short
            not in {"Route Stop", "Location Sample", "Crew Presence", "Rate Limit"}
        ),
        "allow_rename": 0,
        "allow_import": 0,
        "sort_field": "modified",
        "sort_order": "DESC",
    }
    (folder / (slug + ".json")).write_text(json.dumps(data, indent=2) + "\n")
    cls = name.replace(" ", "")
    (folder / (slug + ".py")).write_text(
        "from frappe.model.document import Document\n\nclass "
        + cls
        + "(Document):\n    pass\n"
    )
(ROOT / "__init__.py").touch()
(ROOT.parent / "__init__.py").touch()
print(f"Generated {len(schemas)} DocTypes.")
