"""Stable API boundary consumed by Flutter and React; no framework data leaks."""

from urllib.parse import urlsplit, parse_qs
from pathlib import Path
import re, json, mimetypes
import frappe
from .services.files import attach
from .services import identity
from .services.store import *

PUBLIC_AUTH = {
    "/auth/login": identity.login,
    "/auth/verify": identity.verify,
    "/auth/refresh": identity.refresh,
    "/auth/invitations/verify": identity.invite_verify,
    "/auth/invitations/accept": identity.invite_accept,
    "/auth/recovery/request": identity.recovery,
    "/auth/recovery/confirm": identity.reset,
}


def error(exc):
    frappe.db.rollback()
    frappe.local.response["http_status_code"] = exc.status
    return {"detail": exc.detail}


def actor():
    return getattr(frappe.local, "sarathy_actor", None) or identity.authenticate()


@frappe.whitelist(allow_guest=True, methods=["POST"])
def dispatch(path=None, method="GET", body=None):
    try:
        if not isinstance(path, str) or len(path) > 1000:
            fail(422, "Invalid API path.")
        if isinstance(body, str):
            body = json.loads(body)
        if body is None:
            body = {}
        if not isinstance(body, dict):
            fail(422, "The request body must be an object.")
        parsed = urlsplit(path)
        query = parse_qs(parsed.query)
        path = parsed.path
        if parsed.netloc or parsed.scheme or not path.startswith("/"):
            fail(422, "Use a relative Sarathy API path.")
        if method not in {"GET", "POST", "PUT"}:
            fail(405, "Unsupported API method.")
        if path in PUBLIC_AUTH:
            if method != "POST":
                fail(405, "Use POST for account workflows.")
            result = PUBLIC_AUTH[path](body)
            frappe.db.commit()
            return result
        from .services import maps

        if path == "/maps/style.json":
            return maps.style(query.get("theme", ["dark"])[0])
        if path == "/maps/config":
            return maps.config()
        if path == "/healthz":
            frappe.db.sql("SELECT 1")
            return {
                "status": "ok",
                "service": "Sarathy",
                "backend": "Frappe + ERPNext",
                "persistent": True,
            }
        a = actor()
        if path == "/workspace":
            if method != "GET":
                fail(405, "Use GET to read the workspace.")
            from .services.tracking import heartbeat
            from .services.workspace import snapshot

            heartbeat(a)
            frappe.db.commit()
            return snapshot(a)
        if path == "/auth/logout":
            if method != "POST":
                fail(405, "Use POST to sign out.")
            result = identity.logout(body, a)
            frappe.db.commit()
            return result
        if path == "/auth/password":
            if method != "POST":
                fail(405, "Use POST to change a password.")
            result = identity.change_password(body, a)
            frappe.db.commit()
            return result
        if path == "/commands":
            if method != "POST":
                fail(405, "Use POST to change school data.")
            from .services.commands import execute

            return execute(a, body)
        if path == "/maps/search":
            return maps.search(a, query.get("q", [""])[0])
        if path == "/maps/route":
            if method != "POST":
                fail(405, "Use POST for routing.")
            return maps.routing(a, body)
        match = re.fullmatch(
            r"/trips/([^/]+)/(tracking-session|locations|tracking|history)", path
        )
        if match:
            from .services import tracking

            id, operation = match.groups()
            if operation in {"tracking-session", "locations"} and method != "POST":
                fail(405, "Use POST to share GPS samples.")
            if operation in {"tracking", "history"} and method != "GET":
                fail(405, "Use GET to read tracking.")
            if operation == "tracking-session":
                return tracking.start(a, id, body)
            if operation == "locations":
                return tracking.upload(a, id, body)
            if operation == "tracking":
                return tracking.view(a, trip(a, id))
            return tracking.history(a, id)
        fail(404, "This Sarathy API operation was not found.")
    except identity.ApiError as exc:
        return error(exc)
    except (ValueError, TypeError) as exc:
        return error(identity.ApiError(422, "Check the input values and try again."))
    except (frappe.DuplicateEntryError, frappe.UniqueValidationError):
        return error(
            identity.ApiError(
                409,
                "This contact, registration, admission or record already exists. Refresh before retrying.",
            )
        )
    except frappe.ValidationError as exc:
        return error(identity.ApiError(422, str(exc)))
    except Exception:
        frappe.log_error(title="Sarathy API failure")
        return error(
            identity.ApiError(
                500,
                "Sarathy could not complete this request. No unconfirmed changes were saved.",
            )
        )


@frappe.whitelist(allow_guest=True, methods=["GET"])
def map_style(theme="dark"):
    # Map renderers need a raw style document, rather than Frappe's RPC wrapper.
    from .services.maps import style

    response = style(theme)
    frappe.local.response.update(
        {
            "type": "download",
            "filecontent": json.dumps(response),
            "content_type": "application/json",
            "display_content_as": "inline",
            "filename": "style.json",
        }
    )


def document_for(a, id, write=False):
    d = scoped("Document", id, a)
    if d.staff:
        if a.user_id != d.staff and (write or a.role != "schoolAdmin"):
            fail(404, "Document not found.")
    else:
        require(a, "schoolAdmin", "fleetManager", "driver")
        if write:
            require(a, "schoolAdmin", "fleetManager")
            operational(a)
        elif a.role == "fleetManager":
            operational(a)
        elif a.role == "driver":
            from .services.workspace import snapshot

            if d.vehicle not in {v["id"] for v in snapshot(a)["vehicles"]}:
                fail(404, "Document not found.")
    return d


@frappe.whitelist(allow_guest=True, methods=["POST"])
def upload_document(document_id):
    try:
        a = actor()
        frappe.db.sql(
            "SELECT name FROM `tabSarathy School` WHERE name=%s FOR UPDATE",
            (a.school_id,),
        )
        d = document_for(a, document_id, True)
        if d.status in {"Verified", "Superseded"}:
            fail(
                409,
                "Create a replacement version before uploading a verified document.",
            )
        file = frappe.request.files.get("file")
        if not file:
            fail(422, "Choose a document file.")
        data = file.stream.read(10 * 1024 * 1024 + 1)
        if not data or len(data) > 10 * 1024 * 1024:
            fail(422, "Choose a file between 1 byte and 10 MB.")
        extension = (
            ".png"
            if data.startswith(b"\x89PNG\r\n\x1a\n")
            else ".jpg"
            if data.startswith(b"\xff\xd8\xff")
            else ".pdf"
            if data.startswith(b"%PDF-")
            else None
        )
        if not extension:
            fail(422, "Upload a PNG, JPEG or PDF document.")
        # Never trust the supplied file path, extension or content type.
        attachment = attach(d, data, "document-" + uid() + extension)
        d.file = attachment.file_url
        d.status = "Uploaded"
        d.reviewed_by = None
        d.uploaded_by = a.user_id
        save(d)
        if d.vehicle:
            v = scoped("Vehicle", d.vehicle, a)
            v.approved = 0
            v.status = "Under Review"
            save(v)
        s = school(a)
        s.revision += 1
        save(s)
        audit(a, "Document uploaded", d.name, "Private file; school review required.")
        frappe.db.commit()
        from .services.workspace import snapshot

        return {"workspace": snapshot(a), "result": {"id": d.name}}
    except identity.ApiError as exc:
        return error(exc)


@frappe.whitelist(allow_guest=True, methods=["GET"])
def download_document(document_id):
    try:
        a = actor()
        d = document_for(a, document_id)
        name = (
            frappe.db.get_value("File", {"file_url": d.file, "is_private": 1}, "name")
            if d.file
            else None
        )
        if not name:
            fail(404, "No document file has been uploaded.")
        file = frappe.get_doc("File", name)
        if file.attached_to_doctype != d.doctype or file.attached_to_name != d.name:
            # Frappe may deduplicate identical demo images; permissions still derive
            # from the scoped document and the specific private File association.
            matches = frappe.db.exists(
                "File",
                {
                    "file_url": d.file,
                    "attached_to_doctype": d.doctype,
                    "attached_to_name": d.name,
                    "is_private": 1,
                },
            )
            if not matches:
                fail(404, "Document attachment not found.")
        frappe.local.response.update(
            {
                "type": "download",
                "filename": file.file_name,
                "filecontent": file.get_content(),
                "content_type": mimetypes.guess_type(file.file_name)[0]
                or "application/octet-stream",
                "display_content_as": "inline",
            }
        )
    except identity.ApiError as exc:
        return error(exc)
