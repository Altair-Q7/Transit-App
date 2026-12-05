import frappe
from frappe.custom.doctype.custom_field.custom_field import create_custom_fields


def before_install():
    # Page role links are validated while installing app files, before our own
    # membership schema exists. Only core Frappe Role is touched at this stage.
    from .services.platform_desk import ensure_role

    ensure_role()


def after_install():
    create_custom_fields(
        {
            "User": [
                {
                    "fieldname": "custom_sarathy_id",
                    "label": "Sarathy identifier",
                    "fieldtype": "Data",
                    "unique": 1,
                    "read_only": 1,
                },
                {
                    "fieldname": "custom_sarathy_demo",
                    "label": "Sarathy demo account",
                    "fieldtype": "Check",
                    "read_only": 1,
                },
                {
                    "fieldname": "custom_sarathy_contact_verified",
                    "label": "Sarathy contact verified",
                    "fieldtype": "Check",
                    "read_only": 1,
                },
            ]
        }
    )
    after_migrate()


def after_migrate():
    if frappe.conf.get("sarathy_managed_site"):
        frappe.db.set_single_value("Website Settings", "disable_signup", 1)
    indexes = {
        "Sarathy User Membership": [["school", "user", "role"]],
        "Sarathy Staff Profile": [["school", "user"]],
        "Sarathy Guardian Link": [["school", "student", "guardian"]],
        "Sarathy Notification Read": [["notification", "user"]],
        "Sarathy Command Receipt": [["school", "user", "key"]],
        "Sarathy Crew Presence": [["school", "user"]],
        "Sarathy Location Sample": [
            ["trip", "sample_id"],
            ["tracking_session", "sequence"],
        ],
        "Sarathy Vehicle": [["school", "registration"]],
        "Sarathy Student": [["school", "admission"]],
    }
    for dt, groups in indexes.items():
        if frappe.db.table_exists(dt):
            for fields in groups:
                frappe.db.add_unique(
                    dt,
                    ["`" + f + "`" for f in fields],
                    constraint_name="st_unique_" + "_".join(fields),
                )
    for dt, fields in [
        ("Sarathy Location Sample", ["trip", "captured_at"]),
        ("Sarathy Trip", ["school", "status"]),
        ("Sarathy Session", ["user", "revoked"]),
    ]:
        if frappe.db.table_exists(dt):
            frappe.db.add_index(dt, fields)
    if frappe.db.table_exists("Sarathy User Membership"):
        from .services.platform_desk import provision

        provision()


def protect_identity_fields(doc, method=None):
    if frappe.session.user == "Administrator" or doc.flags.ignore_permissions:
        return
    old = doc.get_doc_before_save()
    for key in [
        "custom_sarathy_id",
        "custom_sarathy_demo",
        "custom_sarathy_contact_verified",
    ]:
        if doc.get(key) != (old.get(key) if old else None):
            frappe.throw(
                "Sarathy identity fields are managed by the account service.",
                frappe.PermissionError,
            )
