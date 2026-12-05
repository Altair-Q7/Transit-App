app_name = "sarathy"
app_title = "Sarathy"
app_publisher = "Sarathy"
app_description = "School transportation and fleet management"
app_email = "development@sarathy.example"
app_license = "AGPL-3.0-only"
required_apps = ["erpnext"]
before_install = "sarathy.install.before_install"
after_install = "sarathy.install.after_install"
after_migrate = "sarathy.install.after_migrate"
scheduler_events = {"daily": ["sarathy.services.jobs.retention"]}
# Native DocType APIs remain inaccessible to Website Users. Role/tenant-filtered
# commands are exposed by the explicit Sarathy API service.

auth_hooks = [
    "sarathy.services.identity.auth_hook",
    "sarathy.services.native_boundary.guard",
]
doc_events = {
    "User": {"validate": "sarathy.install.protect_identity_fields"},
    "Sarathy User Membership": {
        "on_update": "sarathy.services.platform_desk.membership_changed",
        "on_trash": "sarathy.services.platform_desk.membership_changed",
    },
}
boot_session = [
    "sarathy.services.platform_desk.boot_session",
    "sarathy.services.native_boundary.trim_bootinfo",
]

extend_bootinfo = "sarathy.services.native_boundary.trim_bootinfo"
override_whitelisted_methods = {
    "frappe.core.doctype.session_default_settings.session_default_settings.get_session_default_values": "sarathy.services.native_boundary.session_defaults"
}
