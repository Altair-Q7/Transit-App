"""Private attachments from supplied bytes after the caller has checked scope.

The legacy save_file helper resolves global blob hashes before insertion. That
can incorrectly require permission to another tenant's matching private file.
Creating a File from the actual uploaded content lets Frappe validate/deduplicate
bytes without treating this as a request to link somebody else's attachment.
"""

import frappe
from pypdf.errors import PdfReadError
from .identity import ApiError


def attach(document, content, filename):
    try:
        file = frappe.get_doc(
            {
                "doctype": "File",
                "file_name": filename,
                "content": content,
                "is_private": 1,
                "attached_to_doctype": document.doctype,
                "attached_to_name": document.name,
            }
        )
        return file.insert(ignore_permissions=True)
    except PdfReadError as exc:
        raise ApiError(
            422,
            "The PDF could not be read. Choose a valid, unencrypted PDF or a PNG/JPEG image.",
        ) from exc
