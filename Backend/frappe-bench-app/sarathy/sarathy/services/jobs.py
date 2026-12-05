"""Scheduled housekeeping. The permanent demo tenant itself is never reset."""

from datetime import timedelta
import frappe
from .store import now


def retention():
    cutoff = now() - timedelta(
        days=int(frappe.conf.get("sarathy_location_retention_days", 90))
    )
    frappe.db.delete("Sarathy Location Sample", {"captured_at": ["<", cutoff]})
    frappe.db.delete(
        "Sarathy Challenge", {"expires_at": ["<", now() - timedelta(days=1)]}
    )
    frappe.db.delete(
        "Sarathy Rate Limit", {"window_end": ["<", now() - timedelta(days=1)]}
    )
    frappe.db.commit()
