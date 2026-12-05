"""Keep native Frappe's single-organisation directories outside Sarathy tenants.

Frappe's built-in All/Desk User roles permit some contact/address APIs. Sarathy
accounts use scoped application endpoints instead. Run this guard after native
and Sarathy bearer authentication, covering cookies, API keys and legacy RPC.
Internal ERP users without a Sarathy identifier and Administrator retain their
ordinary ERP permissions.
"""

import frappe

CUSTOM_METHODS = {
    "sarathy.api.dispatch",
    "sarathy.api.map_style",
    "sarathy.api.upload_document",
    "sarathy.api.download_document",
    "sarathy.services.platform_desk.request_code",
    "sarathy.services.platform_desk.verify_code",
    "sarathy.services.platform_desk.data",
    "sarathy.services.platform_desk.action",
}
DESK_METHODS = {
    "login",
    "logout",
    "frappe.auth.get_logged_user",
    "frappe.desk.desk_page.getpage",
    "frappe.sessions.get_boot_assets_json",
    "frappe.core.doctype.session_default_settings.session_default_settings.get_session_default_values",
    "sarathy.services.native_boundary.session_defaults",
    "frappe.desk.doctype.notification_log.notification_log.get_notification_logs",
    "frappe.realtime.get_user_info",
}


def protected_user(user=None):
    user = user or frappe.session.user
    return bool(
        user not in {"Administrator", "Guest", "", None}
        and frappe.db.get_value("User", user, "custom_sarathy_id")
    )


def _effective_method(request):
    """Match Frappe's cmd-before-router precedence on already-decoded paths."""
    method = frappe.local.form_dict.get("cmd")
    if method:
        return method
    for prefix in ("/api/method/", "/api/v1/method/"):
        if request.path.startswith(prefix):
            # Frappe v1 deliberately ignores the remaining path segments.
            return request.path[len(prefix) :].split("/", 1)[0]
    prefix = "/api/v2/method/"
    if request.path.startswith(prefix):
        parts = request.path[len(prefix) :].rstrip("/").split("/")
        # V2 accepts a dotted method or a DocType/controller-method pair.
        # This name is used for signup denial only; protected users cannot use v2.
        if len(parts) in {1, 2}:
            return parts[-1]
    return None


def guard():
    request = getattr(frappe.local, "request", None)
    if not request:
        return
    path = request.path
    method = _effective_method(request)
    if (
        frappe.conf.get("sarathy_managed_site")
        and isinstance(method, str)
        and method.rsplit(".", 1)[-1] in {"sign_up", "signup"}
    ):
        frappe.throw(
            "Accounts are created through school invitations.", frappe.PermissionError
        )
    if not method and not path.startswith("/api/"):
        return
    if not protected_user():
        return
    if (
        (path == "/api/v2" or path.startswith("/api/v2/"))
        or not isinstance(method, str)
        or method not in CUSTOM_METHODS | DESK_METHODS
    ):
        frappe.throw(
            "Use the school-scoped Sarathy application endpoints.",
            frappe.PermissionError,
        )
    page = frappe.local.form_dict.get("name")
    if method == "frappe.desk.desk_page.getpage" and (
        not isinstance(page, str)
        or page not in {"sarathy-platform", "permission-denied", "not-found"}
    ):
        frappe.throw(
            "This account is limited to the Sarathy platform workspace.",
            frappe.PermissionError,
        )


@frappe.whitelist()
def session_defaults():
    if protected_user():
        return []
    from frappe.core.doctype.session_default_settings.session_default_settings import (
        get_session_default_values,
    )

    return get_session_default_values()


def trim_bootinfo(bootinfo):
    """Remove ERP business records/defaults; retain schema and the user's UI data."""
    if not protected_user():
        return
    bootinfo["docs"] = [
        doc
        for doc in bootinfo.get("docs", [])
        if str(doc.get("doctype", "")).lstrip(":") != "Company"
    ]
    for key in ["customer_count", "current_fiscal_year"]:
        bootinfo.pop(key, None)
    for key in [
        "letter_heads",
        "email_accounts",
        "all_accounts",
        "frequently_visited_links",
    ]:
        if key in bootinfo:
            bootinfo[key] = []
    user_info = bootinfo.get("user_info")
    if isinstance(user_info, dict):
        bootinfo["user_info"] = {
            k: v for k, v in user_info.items() if k == frappe.session.user
        }
    for defaults in [
        bootinfo.get("sysdefaults"),
        bootinfo.get("user", {}).get("defaults"),
    ]:
        if not isinstance(defaults, dict):
            continue
        for key in list(defaults):
            if any(
                word in key.casefold()
                for word in [
                    "company",
                    "bank",
                    "account",
                    "cost_center",
                    "warehouse",
                    "fiscal",
                    "customer",
                    "supplier",
                    "price_list",
                ]
            ):
                defaults.pop(key, None)
