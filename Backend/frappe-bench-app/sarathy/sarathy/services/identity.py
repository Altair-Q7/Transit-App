"""Sarathy's scoped mobile/web identity on native Frappe Users.

Passwords stay in Frappe's password store. Public tokens are random opaque values;
only keyed hashes enter private Sarathy DocTypes. Desk/ERP permissions are never
inferred from a client's selected role. Every token use rechecks its membership.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
import hashlib
import hmac
import html
import secrets

import frappe
from frappe.utils import get_datetime
from frappe.utils.password import check_password, update_password, passlibctx

SCHOOL = "Sarathy School"
MEMBERSHIP = "Sarathy User Membership"
SESSION = "Sarathy Session"
CHALLENGE = "Sarathy Challenge"
INVITATION = "Sarathy Invitation"
RATE_LIMIT = "Sarathy Rate Limit"
ROLES = {"superAdmin", "schoolAdmin", "fleetManager", "driver", "attendant", "parent"}
MFA_ROLES = {"superAdmin", "schoolAdmin", "fleetManager"}
ACCESS_SECONDS = 900
REFRESH_DAYS = 14
CODE_SECONDS = 300
# Frappe v15 does not hash-check a missing account. Equalise that path locally.
_DUMMY_PASSWORD_HASH = passlibctx.hash(secrets.token_urlsafe(32))


class ApiError(Exception):
    def __init__(self, status: int, detail: str):
        self.status = status
        self.detail = detail
        super().__init__(detail)


def fail(status: int, detail: str):
    raise ApiError(status, detail)


@dataclass(frozen=True)
class Actor:
    user_id: str
    role: str
    school_id: str
    is_demo: bool
    session_id: str
    demo_account: bool = False


def _now():
    # These private DateTime fields consistently contain UTC without a SQL offset.
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _date(value):
    parsed = get_datetime(value)
    if parsed.tzinfo:
        parsed = parsed.astimezone(timezone.utc).replace(tzinfo=None)
    return parsed


def _enabled(value):
    return value is True or value == 1 or str(value).casefold() in {"1", "true"}


def _config(key, default=None):
    return frappe.conf.get(key, default)


def _digest(value: str):
    secret = _config("sarathy_token_secret", "")
    if not isinstance(secret, str) or len(secret) < 32:
        fail(
            503,
            "Account security is not configured. Contact the platform administrator.",
        )
    return hmac.new(secret.encode(), value.encode(), hashlib.sha256).hexdigest()


def _body(body, allowed):
    if body is None:
        body = {}
    if not isinstance(body, dict):
        fail(422, "Send an object containing the requested fields.")
    unexpected = set(body) - set(allowed)
    if unexpected:
        fail(422, "Unexpected fields: " + ", ".join(sorted(unexpected)))
    return body


def _text(body, key, minimum=1, maximum=256, required=True):
    value = body.get(key)
    if value is None and not required:
        return None
    if not isinstance(value, str) or not minimum <= len(value) <= maximum:
        fail(422, f"Enter a valid {key}.")
    return value


def _phone(value):
    value = "".join(char for char in value if char.isdigit())
    if len(value) == 14 and value.startswith("0091"):
        return value[4:]
    if len(value) == 12 and value.startswith("91"):
        return value[2:]
    return value


def _contact(value):
    return value.strip().casefold() if "@" in value else _phone(value)


def _ip():
    # Frappe configures trusted proxy handling; do not independently trust headers.
    return str(getattr(frappe.local, "request_ip", None) or "unknown")


def _get(doctype, name):
    if not name or not frappe.db.exists(doctype, name):
        return None
    return frappe.get_doc(doctype, name)


def _lock(doctype, name):
    # DocType names are private constants, never supplied by a request.
    rows = frappe.db.sql(
        f"SELECT name FROM `tab{doctype}` WHERE name=%s FOR UPDATE", (name,)
    )
    return frappe.get_doc(doctype, name) if rows else None


def _save(doc):
    return doc.save(ignore_permissions=True)


def _insert(doctype, **values):
    return frappe.get_doc({"doctype": doctype, **values}).insert(
        ignore_permissions=True
    )


def _throttle(purpose, identity, limit, seconds=900):
    """Persist an atomic attempt before business changes can be rolled back."""
    key = _digest("rate|" + purpose + "|" + identity)
    name = frappe.db.get_value(RATE_LIMIT, {"key": key}, "name")
    if not name:
        frappe.db.savepoint("sarathy_rate_insert")
        try:
            counter = _insert(RATE_LIMIT, key=key, window_end=_now(), attempts=0)
            name = counter.name
        except (frappe.DuplicateEntryError, frappe.UniqueValidationError):
            frappe.db.rollback(save_point="sarathy_rate_insert")
            name = frappe.db.get_value(RATE_LIMIT, {"key": key}, "name")
    counter = _lock(RATE_LIMIT, name)
    if not counter:
        fail(503, "Account protection is temporarily unavailable. Try again.")
    stamp = _now()
    if not counter.window_end or _date(counter.window_end) <= stamp:
        counter.window_end = stamp + timedelta(seconds=seconds)
        counter.attempts = 0
    counter.attempts = int(counter.attempts or 0) + 1
    _save(counter)
    frappe.db.commit()
    if counter.attempts > limit:
        fail(429, "Too many requests. Wait before trying again.")


def _issuance_limits(purpose, contact):
    _throttle("issue:" + purpose + ":ip", _ip(), 50)
    _throttle("issue:" + purpose + ":contact", _contact(contact), 5)


def _find_user(contact):
    key = _contact(contact)
    field = "email" if "@" in contact else "mobile_no"
    name = frappe.db.get_value("User", {field: key}, "name") if key else None
    return _get("User", name)


def _member_user(member, contact_verified=True, active=True):
    if (
        not member
        or member.role not in ROLES
        or (active and not _enabled(member.active))
    ):
        fail(403, "This school membership is inactive or pending activation.")
    user = _get("User", member.user)
    school = _get(SCHOOL, member.school)
    if not user or not _enabled(user.enabled) or not school:
        fail(403, "Account or school membership is unavailable.")
    if contact_verified and not _enabled(user.get("custom_sarathy_contact_verified")):
        fail(403, "Verify the invited account contact first.")
    if _enabled(user.get("custom_sarathy_demo")) and (
        not _enabled(school.is_demo)
        or not _enabled(_config("sarathy_demo_enabled", False))
    ):
        fail(403, "This demo account cannot access this school.")
    return user, school


def _demo(user, school):
    return bool(
        user
        and school
        and _enabled(user.get("custom_sarathy_demo"))
        and _enabled(school.is_demo)
        and _enabled(_config("sarathy_demo_enabled", False))
    )


def _mail_ready(user=None, school=None):
    if _demo(user, school):
        return
    if not frappe.db.exists("Email Account", {"enable_outgoing": 1}):
        fail(
            503,
            "Secure email delivery is unavailable. Configure an outgoing Email Account before continuing.",
        )


def _audit(actor, action, detail=""):
    # Audit details deliberately contain no passwords, codes or tokens.
    _insert(
        "Sarathy Audit Event",
        school=actor.school_id,
        actor=actor.user_id,
        action=action,
        record_id=actor.user_id,
        detail=detail,
        time=_now(),
    )


def _invalidate_codes(user, purpose=None, membership=None):
    filters = {"user": user, "consumed": 0}
    if purpose is not None:
        filters["purpose"] = purpose
    if membership is not None:
        filters["membership"] = membership
    for name in frappe.get_all(CHALLENGE, filters=filters, pluck="name"):
        frappe.db.set_value(CHALLENGE, name, "consumed", 1, update_modified=False)


def _challenge(user, member, purpose):
    user, school = _member_user(
        member,
        contact_verified=purpose == "mfa",
        active=not purpose.startswith("invite:"),
    )
    _mail_ready(user, school)
    demo = _demo(user, school)
    code = "246810" if demo else f"{secrets.randbelow(1000000):06d}"
    _invalidate_codes(user.name, purpose, member.name)
    challenge = _insert(
        CHALLENGE,
        school=school.name,
        user=user.name,
        membership=member.name,
        purpose=purpose,
        code_hash=_digest(code),
        expires_at=_now() + timedelta(seconds=CODE_SECONDS),
        attempts=0,
        consumed=0,
    )
    if not demo:
        frappe.sendmail(
            recipients=[user.email],
            subject="Sarathy verification code",
            message=f"<p>Your Sarathy verification code is <strong>{html.escape(code)}</strong>.</p><p>It expires in five minutes.</p>",
            delayed=True,
        )
    result = {
        "mfaRequired": True,
        "challengeId": challenge.name,
        "expiresIn": CODE_SECONDS,
    }
    if demo:
        result["demoCode"] = code
    return result


def _consume(body, purpose, expected_user=None, expected_member=None):
    name = _text(body, "challengeId", maximum=140)
    code = _text(body, "code", minimum=6, maximum=6)
    if not code.isascii() or not code.isdigit():
        fail(422, "Enter the six digit verification code.")
    peek = _get(CHALLENGE, name)
    family = purpose.split(":", 1)[0]
    _throttle("verify:" + family + ":ip", _ip(), 60)
    if peek:
        _throttle("verify:" + family + ":account", peek.user, 10)
    challenge = _lock(CHALLENGE, name)
    if (
        not challenge
        or _enabled(challenge.consumed)
        or _date(challenge.expires_at) <= _now()
        or int(challenge.attempts or 0) >= 5
        or challenge.purpose != purpose
        or (expected_user is not None and challenge.user != expected_user)
        or (expected_member is not None and challenge.membership != expected_member)
    ):
        fail(400, "The verification code is invalid or expired.")
    challenge.attempts = int(challenge.attempts or 0) + 1
    if not hmac.compare_digest(challenge.code_hash, _digest(code)):
        _save(challenge)
        frappe.db.commit()
        fail(400, "The verification code is invalid or expired.")
    challenge.consumed = 1
    _save(challenge)
    member = _get(MEMBERSHIP, challenge.membership)
    if not member or member.user != challenge.user or member.school != challenge.school:
        fail(400, "The verification code no longer belongs to an available membership.")
    return challenge, member


def require(actor, *roles):
    if actor.role not in roles:
        fail(403, "Your account cannot perform this action.")


def actor_membership(actor):
    session = _get(SESSION, actor.session_id)
    if (
        not session
        or _enabled(session.revoked)
        or _date(session.expires_at) <= _now()
        or _date(session.access_expires_at) <= _now()
        or session.user != actor.user_id
        or session.school != actor.school_id
    ):
        fail(401, "Your session expired. Sign in again.")
    member = _get(MEMBERSHIP, session.membership)
    _member_user(member)
    if (
        member.user != actor.user_id
        or member.school != actor.school_id
        or member.role != actor.role
    ):
        fail(401, "Your school membership changed. Sign in again.")
    return member


def user_view(actor):
    user = frappe.get_doc("User", actor.user_id)
    school = frappe.get_doc(SCHOOL, actor.school_id)
    return {
        "id": user.get("custom_sarathy_id") or user.name,
        "name": user.full_name or user.first_name or user.name,
        "email": user.email,
        "phone": user.mobile_no or user.get("phone") or "",
        "role": actor.role,
        "schoolId": school.name,
        "schoolName": school.title,
        "isDemo": _enabled(school.is_demo),
        "contactVerified": _enabled(user.get("custom_sarathy_contact_verified")),
    }


def _issue(user, member, existing=None):
    user, school = _member_user(member)
    access = secrets.token_urlsafe(32)
    refresh_token = secrets.token_urlsafe(48)
    session = existing or frappe.get_doc({"doctype": SESSION})
    session.update(
        {
            "school": school.name,
            "user": user.name,
            "membership": member.name,
            "access_hash": _digest(access),
            "refresh_hash": _digest(refresh_token),
            "expires_at": _now() + timedelta(days=REFRESH_DAYS),
            "access_expires_at": _now() + timedelta(seconds=ACCESS_SECONDS),
            "revoked": 0,
        }
    )
    if existing:
        _save(session)
    else:
        session.insert(ignore_permissions=True)
    actor = Actor(
        user.name,
        member.role,
        school.name,
        _enabled(school.is_demo),
        session.name,
        _enabled(user.get("custom_sarathy_demo")),
    )
    return {
        "accessToken": access,
        "refreshToken": refresh_token,
        "expiresIn": ACCESS_SECONDS,
        "user": user_view(actor),
    }


def authenticate():
    request = getattr(frappe.local, "request", None) or getattr(frappe, "request", None)
    header = request.headers.get("Authorization", "") if request else ""
    parts = header.split()
    if len(parts) != 2 or parts[0].casefold() != "bearer" or len(parts[1]) > 256:
        fail(401, "Sign in to continue.")
    name = frappe.db.get_value(SESSION, {"access_hash": _digest(parts[1])}, "name")
    session = _get(SESSION, name)
    if (
        not session
        or _enabled(session.revoked)
        or _date(session.expires_at) <= _now()
        or _date(session.access_expires_at) <= _now()
    ):
        fail(401, "Your session expired or was revoked. Sign in again.")
    member = _get(MEMBERSHIP, session.membership)
    user, school = _member_user(member)
    if session.user != user.name or session.school != school.name:
        fail(401, "Your session no longer belongs to this school membership.")
    return Actor(
        user.name,
        member.role,
        school.name,
        _enabled(school.is_demo),
        session.name,
        _enabled(user.get("custom_sarathy_demo")),
    )


def auth_hook():
    """Let the scoped RPC accept Sarathy bearer tokens before Frappe routing.

    This hook deliberately does not authenticate an opaque Sarathy token for
    native Desk, resource, password-management or other installed-app endpoints.
    """
    request = getattr(frappe.local, "request", None) or getattr(frappe, "request", None)
    if not request:
        return
    path = request.path.rstrip("/")
    allowed = {
        "/api/method/sarathy.api.dispatch",
        "/api/method/sarathy.api.upload_document",
        "/api/method/sarathy.api.download_document",
        "/api/method/sarathy.services.platform_desk.data",
        "/api/method/sarathy.services.platform_desk.action",
    }
    if path not in allowed or not request.headers.get("Authorization"):
        return
    try:
        actor = authenticate()
    except ApiError as error:
        raise frappe.AuthenticationError(error.detail) from error
    # Frappe clears form_dict when switching users. Preserve the parsed RPC
    # envelope and multipart/query arguments, as its native OAuth handler does.
    form_dict = frappe.local.form_dict
    frappe.set_user(actor.user_id)
    frappe.local.form_dict = form_dict
    frappe.local.sarathy_actor = actor


def login(body):
    body = _body(body, {"contact", "password", "schoolId"})
    contact = _text(body, "contact", minimum=3, maximum=254)
    password = _text(body, "password", maximum=256)
    school_id = _text(body, "schoolId", maximum=140, required=False)
    _throttle("login:ip", _ip(), 100)
    _throttle("login:contact", _contact(contact), 20)
    user = _find_user(contact)
    try:
        # Frappe's password checker also performs its native password-size and hash rules.
        if not user:
            passlibctx.verify(password, _DUMMY_PASSWORD_HASH)
            raise frappe.AuthenticationError
        check_password(user.name, password)
    except frappe.AuthenticationError:
        _throttle("login:failed-contact", _contact(contact), 5)
        fail(401, "Check your account details and try again.")
    if (
        not user
        or not _enabled(user.enabled)
        or not _enabled(user.get("custom_sarathy_contact_verified"))
    ):
        fail(401, "Check your account details and try again.")
    filters = {"user": user.name, "active": 1}
    if school_id:
        filters["school"] = school_id
    names = frappe.get_all(
        MEMBERSHIP, filters=filters, pluck="name", limit_page_length=3
    )
    if not names:
        fail(403, "This school membership is inactive or pending activation.")
    if len(names) > 1:
        fail(409, "Enter the School ID for the membership you want to use.")
    member = frappe.get_doc(MEMBERSHIP, names[0])
    _member_user(member)
    if member.role in MFA_ROLES:
        _issuance_limits("mfa", contact)
        result = _challenge(user, member, "mfa")
    else:
        result = _issue(user, member)
    _audit(
        Actor(user.name, member.role, member.school, False, ""),
        "Password login accepted",
    )
    return result


def verify(body):
    body = _body(body, {"challengeId", "code"})
    _, member = _consume(body, "mfa")
    if member.role not in MFA_ROLES:
        fail(400, "This account does not use this verification workflow.")
    user, school = _member_user(member)
    result = _issue(user, member)
    _audit(
        Actor(user.name, member.role, school.name, _enabled(school.is_demo), ""),
        "MFA login completed",
    )
    return result


def refresh(body):
    body = _body(body, {"refreshToken"})
    token = _text(body, "refreshToken", maximum=256)
    _throttle("refresh:ip", _ip(), 200)
    name = frappe.db.get_value(SESSION, {"refresh_hash": _digest(token)}, "name")
    session = _lock(SESSION, name) if name else None
    if not session or _enabled(session.revoked) or _date(session.expires_at) <= _now():
        fail(401, "Session expired. Sign in again.")
    # Recheck the token after acquiring the lock; two refreshes cannot use one token.
    if not hmac.compare_digest(session.refresh_hash, _digest(token)):
        fail(401, "This refresh token was already used. Sign in again.")
    member = _get(MEMBERSHIP, session.membership)
    user, school = _member_user(member)
    if session.user != user.name or session.school != school.name:
        fail(401, "Session membership is unavailable.")
    return _issue(user, member, session)


def logout(body, actor):
    body = _body(body, {"refreshToken"})
    session = _lock(SESSION, actor.session_id)
    if (
        not session
        or session.user != actor.user_id
        or session.school != actor.school_id
    ):
        fail(401, "Your session expired. Sign in again.")
    session.revoked = 1
    _save(session)
    return {"ok": True}


def _valid_password(value):
    return (
        isinstance(value, str)
        and 8 <= len(value) <= 256
        and any(char.isdigit() for char in value)
        and any(not char.isalnum() for char in value)
    )


def _revoke_sessions(user, except_session=None):
    filters = {"user": user, "revoked": 0}
    for name in frappe.get_all(SESSION, filters=filters, pluck="name"):
        if name != except_session:
            frappe.db.set_value(SESSION, name, "revoked", 1, update_modified=False)


def change_password(body, actor):
    body = _body(body, {"oldPassword", "newPassword"})
    old = _text(body, "oldPassword", maximum=256)
    new = _text(body, "newPassword", minimum=8, maximum=256)
    if not _valid_password(new):
        fail(422, "Use at least eight characters, a number and a special character.")
    actor_membership(actor)
    _throttle("password:account", actor.user_id, 10)
    try:
        check_password(actor.user_id, old)
    except frappe.AuthenticationError:
        fail(400, "Current password is incorrect.")
    update_password(actor.user_id, new, logout_all_sessions=True)
    _invalidate_codes(actor.user_id)
    _revoke_sessions(actor.user_id, actor.session_id)
    _audit(actor, "Password changed")
    return {"ok": True}


def _invitation(body):
    token = _text(body, "token", maximum=256)
    contact = _text(body, "contact", minimum=3, maximum=254)
    name = frappe.db.get_value(INVITATION, {"token_hash": _digest(token)}, "name")
    invitation = _get(INVITATION, name)
    user = _find_user(contact)
    if (
        not invitation
        or _enabled(invitation.accepted)
        or _date(invitation.expires_at) <= _now()
        or not user
        or invitation.user != user.name
    ):
        fail(400, "Invitation and contact do not match, or the invitation expired.")
    member = _get(MEMBERSHIP, invitation.membership)
    if not member or member.user != user.name or member.school != invitation.school:
        fail(400, "Invitation membership is unavailable.")
    _member_user(member, contact_verified=False, active=False)
    return invitation, user, member


def invite_verify(body):
    body = _body(body, {"token", "contact"})
    contact = _text(body, "contact", minimum=3, maximum=254)
    _issuance_limits("invitation", contact)
    invitation, user, member = _invitation(body)
    result = _challenge(user, member, "invite:" + invitation.name)
    result.update(
        {
            "accountId": user.get("custom_sarathy_id") or user.name,
            "role": member.role,
            "email": user.email,
            "schoolId": member.school,
        }
    )
    return result


def invite_accept(body):
    body = _body(body, {"token", "contact", "challengeId", "code", "password"})
    _throttle("invitation:accept:ip", _ip(), 60)
    invitation, user, member = _invitation(body)
    password = _text(body, "password", minimum=8, maximum=256)
    if not _valid_password(password):
        fail(422, "Use at least eight characters, a number and a special character.")
    _, member = _consume(body, "invite:" + invitation.name, user.name, member.name)
    invitation = _lock(INVITATION, invitation.name)
    if (
        not invitation
        or invitation.user != user.name
        or invitation.membership != member.name
        or _enabled(invitation.accepted)
        or _date(invitation.expires_at) <= _now()
    ):
        fail(400, "Invitation is invalid, expired or already used.")
    user, _ = _member_user(member, contact_verified=False, active=False)
    update_password(user.name, password, logout_all_sessions=True)
    frappe.db.set_value("User", user.name, "custom_sarathy_contact_verified", 1)
    _invalidate_codes(user.name)
    _revoke_sessions(user.name)
    invitation.accepted = 1
    _save(invitation)
    school = _lock(SCHOOL, invitation.school)
    member = _lock(MEMBERSHIP, member.name)
    if (
        not school
        or not member
        or member.user != user.name
        or member.school != school.name
    ):
        fail(400, "Invitation membership is unavailable.")
    if (
        member.role == "schoolAdmin"
        and _enabled(member.is_primary)
        and not _enabled(member.active)
        and school.status in {"Invited", "Onboarding", "Onboarding Complete"}
    ):
        others = frappe.get_all(
            MEMBERSHIP,
            filters={
                "school": school.name,
                "role": "schoolAdmin",
                "active": 1,
                "name": ["!=", member.name],
            },
            pluck="name",
            limit_page_length=1,
        )
        if not others:
            member.active = 1
            _save(member)
    actor = Actor(
        user.name,
        member.role,
        member.school,
        _enabled(school.is_demo),
        "",
        _enabled(user.get("custom_sarathy_demo")),
    )
    _audit(
        actor,
        "Invitation accepted",
        "Contact verification is separate from school activation, staff review and guardian approval.",
    )
    return {
        "ok": True,
        "message": "Contact verified. Continue with personal documents and school approval.",
    }


def recovery(body):
    body = _body(body, {"contact"})
    contact = _text(body, "contact", minimum=3, maximum=254)
    _issuance_limits("recovery", contact)
    user = _find_user(contact)
    names = (
        frappe.get_all(
            MEMBERSHIP,
            filters={"user": user.name, "active": 1},
            pluck="name",
            limit_page_length=1,
        )
        if user
        else []
    )
    member = _get(MEMBERSHIP, names[0]) if names else None
    school = _get(SCHOOL, member.school) if member else None
    # Without outgoing mail, known real and unknown contacts fail identically.
    # Public demo accounts alone can use their documented local demo code.
    _mail_ready(user, school)
    result = {
        "challengeId": secrets.token_hex(16),
        "message": "If this account exists, a recovery code has been prepared.",
    }
    if (
        user
        and member
        and _enabled(user.enabled)
        and _enabled(user.get("custom_sarathy_contact_verified"))
    ):
        issued = _challenge(user, member, "recovery")
        result["challengeId"] = issued["challengeId"]
    return result


def reset(body):
    body = _body(body, {"challengeId", "code", "password"})
    password = _text(body, "password", minimum=8, maximum=256)
    if not _valid_password(password):
        fail(422, "Use at least eight characters, a number and a special character.")
    _, member = _consume(body, "recovery")
    user, school = _member_user(member)
    update_password(user.name, password, logout_all_sessions=True)
    _invalidate_codes(user.name)
    _revoke_sessions(user.name)
    _audit(
        Actor(user.name, member.role, school.name, _enabled(school.is_demo), ""),
        "Password recovered",
    )
    return {"ok": True}
