"""Authorised driver telemetry, capture-time freshness and durable offline batches.

Every write locks School before Trip, matching fleet commands. A batch can arrive
late or out of order; its IDs are idempotent and both time neighbours are checked.
No routing-derived ETA is invented when the routing provider is unavailable.
"""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
import hashlib
import json
import math

import frappe

from .identity import actor_membership, require
from . import store

TRACKING = "Sarathy Tracking Session"
SAMPLE = "Sarathy Location Sample"
PRESENCE = "Sarathy Crew Presence"


def _number_config(key, default, minimum, maximum):
    value = frappe.conf.get("sarathy_" + key, default)
    if type(value) not in {int, float} or not math.isfinite(value):
        return default
    return max(minimum, min(maximum, value))


def _update_seconds():
    return int(_number_config("location_update_seconds", 10, 5, 300))


def _stale_seconds():
    return int(_number_config("location_stale_seconds", 30, 10, 600))


def _online_seconds():
    return int(_number_config("crew_online_seconds", 60, 10, 300))


def _max_accuracy():
    return _number_config("location_max_accuracy", 100, 1, 10000)


def _max_speed():
    return _number_config("location_max_speed", 55, 1, 150)


def _utc(value, external=False):
    try:
        parsed = (
            value
            if isinstance(value, datetime)
            else datetime.fromisoformat(str(value).replace("Z", "+00:00"))
        )
        if external and parsed.tzinfo is None:
            raise ValueError()
        if parsed.tzinfo:
            return parsed.astimezone(timezone.utc).replace(tzinfo=None)
        return parsed
    except (ValueError, TypeError, OverflowError):
        store.fail(422, "Capture time must be an ISO timestamp with a timezone.")


def _id(value, field, minimum=1, maximum=140):
    if (
        not isinstance(value, str)
        or not minimum <= len(value) <= maximum
        or value != value.strip()
    ):
        store.fail(422, "Enter a valid " + field + ".")
    return value


def _finite(value, field, minimum, maximum, optional=False):
    if optional and value is None:
        return None
    if (
        type(value) not in {int, float}
        or not math.isfinite(value)
        or not minimum <= value <= maximum
    ):
        store.fail(422, "Enter a finite, valid " + field + ".")
    return float(value)


def _locked_school(actor):
    rows = frappe.db.sql(
        "SELECT name FROM `tabSarathy School` WHERE name=%s FOR UPDATE",
        (actor.school_id,),
    )
    if not rows:
        store.fail(404, "School not found.")


def _write_trip(actor, trip_id):
    require(actor, "driver")
    actor_membership(actor)
    _locked_school(actor)
    store.operational(actor)
    rows = frappe.db.sql(
        "SELECT name FROM `tabSarathy Trip` WHERE name=%s AND school=%s FOR UPDATE",
        (trip_id, actor.school_id),
    )
    if not rows:
        store.fail(404, "Trip not found in your school.")
    trip = store.get("Trip", trip_id)
    if trip.driver != actor.user_id:
        store.fail(403, "Only the assigned driver can publish this bus location.")
    if trip.status not in store.ACTIVE:
        store.fail(409, "This trip is not active. No more locations are accepted.")
    return trip


def heartbeat(actor):
    """Presence comes from an authenticated request, never a client timestamp."""
    if actor.role not in {"driver", "attendant"}:
        return {"online": False, "serverTime": store.iso(store.now())}
    actor_membership(actor)
    _locked_school(actor)
    name = frappe.db.get_value(
        PRESENCE, {"school": actor.school_id, "user": actor.user_id}, "name"
    )
    stamp = store.now()
    if name:
        frappe.db.set_value(PRESENCE, name, "last_seen", stamp, update_modified=False)
    else:
        store.insert(
            "Crew Presence", school=actor.school_id, user=actor.user_id, last_seen=stamp
        )
    return {
        "online": True,
        "serverTime": store.iso(stamp),
        "staleAfterSeconds": _online_seconds(),
    }


def both_online(trip):
    cutoff = store.now() - timedelta(seconds=_online_seconds())
    for user, role in [(trip.driver, "driver"), (trip.attendant, "attendant")]:
        seen = frappe.db.get_value(
            PRESENCE, {"school": trip.school, "user": user}, "last_seen"
        )
        if not seen or _utc(seen) < cutoff:
            return False
        sessions = frappe.get_all(
            "Sarathy Session",
            filters={
                "school": trip.school,
                "user": user,
                "revoked": 0,
                "expires_at": [">", store.now()],
                "access_expires_at": [">", store.now()],
            },
            fields=["membership"],
        )
        if not any(
            frappe.db.exists(
                "Sarathy User Membership",
                {
                    "name": row.membership,
                    "school": trip.school,
                    "user": user,
                    "role": role,
                    "active": 1,
                },
            )
            for row in sessions
        ):
            return False
    return True


def distance(a, b):
    p1, p2 = math.radians(a.latitude), math.radians(b.latitude)
    dl = math.radians(b.longitude - a.longitude)
    dp = p2 - p1
    h = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 6371000 * 2 * math.asin(min(1, math.sqrt(max(0, h))))


def _sample(raw):
    store.clean(
        raw,
        "sampleId",
        "sequence",
        "capturedAt",
        "latitude",
        "longitude",
        "accuracy",
        "speed",
        "heading",
        "source",
    )
    sample_id = _id(raw.get("sampleId"), "sampleId", 8, 80)
    sequence = raw.get("sequence")
    if type(sequence) is not int or not 0 <= sequence <= 2147483647:
        store.fail(422, "Sequence must be an integer from 0 to 2147483647.")
    source = raw.get("source", "gps")
    if not isinstance(source, str) or source not in {"gps", "demo"}:
        store.fail(422, "Select a known GPS source.")
    heading = _finite(raw.get("heading"), "heading", 0, 360, True)
    normalised = {
        "sampleId": sample_id,
        "sequence": sequence,
        "capturedAt": store.iso(_utc(raw.get("capturedAt"), external=True)),
        "latitude": _finite(raw.get("latitude"), "latitude", -90, 90),
        "longitude": _finite(raw.get("longitude"), "longitude", -180, 180),
        "accuracy": _finite(raw.get("accuracy"), "accuracy", 0.000001, 100000),
        "speed": _finite(raw.get("speed"), "speed", 0, 10000, True),
        "heading": 0.0 if heading == 360 else heading,
        "source": source,
    }
    fingerprint = hashlib.sha256(
        json.dumps(
            normalised, sort_keys=True, separators=(",", ":"), allow_nan=False
        ).encode()
    ).hexdigest()
    return SimpleNamespace(
        sample_id=sample_id,
        sequence=sequence,
        captured_at=_utc(normalised["capturedAt"]),
        latitude=normalised["latitude"],
        longitude=normalised["longitude"],
        accuracy=normalised["accuracy"],
        speed=normalised["speed"],
        heading=normalised["heading"],
        source=source,
        fingerprint=fingerprint,
    )


def _latest(trip_id):
    found = frappe.get_all(
        SAMPLE,
        filters={"trip": trip_id},
        fields=["name"],
        order_by="captured_at desc, received_at desc",
        limit_page_length=1,
    )
    return frappe.get_doc(SAMPLE, found[0].name) if found else None


def _known(sample, field):
    if frappe.get_meta(SAMPLE).has_field(field + "_known"):
        return bool(sample.get(field + "_known"))
    # Old records without flags can only establish that a nonzero value existed.
    return sample.get(field) not in {None, 0}


def _sample_view(sample):
    if not sample:
        return None
    return {
        "sampleId": sample.sample_id,
        "sequence": sample.sequence,
        "latitude": sample.latitude,
        "longitude": sample.longitude,
        "accuracy": sample.accuracy,
        "speed": sample.speed if _known(sample, "speed") else None,
        "heading": sample.heading if _known(sample, "heading") else None,
        "source": sample.source,
        "capturedAt": store.iso(_utc(sample.captured_at)),
        "receivedAt": store.iso(_utc(sample.received_at)),
    }


def _require_reader(actor):
    if (
        actor.role in store.STAFF
        and frappe.db.get_value(
            "Sarathy Staff Profile",
            {"school": actor.school_id, "user": actor.user_id},
            "status",
        )
        != "Verified"
    ):
        store.fail(
            403,
            "Independent school verification is required before viewing operational tracking.",
        )


def view(actor, trip):
    _require_reader(actor)
    if not store.can_read_trip(actor, trip):
        store.fail(404, "Trip not found.")
    sample = _latest(trip.name)
    age = (
        max(0, (store.now() - _utc(sample.captured_at)).total_seconds())
        if sample
        else None
    )
    stale = sample is None or age > _stale_seconds()
    connection = (
        "completed"
        if trip.status in store.FINISHED
        else "unavailable"
        if sample is None
        else "stale"
        if stale
        else "live"
    )
    route = (
        store.loads(trip.route_snapshot_json)
        if trip.route_snapshot_json
        else store.route_view(store.get("Route", trip.route))
    )
    source = sample.source if sample else trip.location_mode
    return {
        "tripId": trip.name,
        "status": trip.status,
        "source": source,
        "isSimulated": source == "demo",
        "stale": stale,
        "connection": connection,
        "ageSeconds": round(age) if age is not None else None,
        "routeGeometry": route.get("geometry"),
        "stops": route.get("stops", []),
        "eta": None,
        **(_sample_view(sample) or {}),
    }


def start(actor, trip_id, body):
    store.clean(body, "deviceId", "source")
    device_id = _id(body.get("deviceId"), "deviceId", 8, 200)
    source = body.get("source", "gps")
    if not isinstance(source, str) or source not in {"gps", "demo"}:
        store.fail(422, "Select a known GPS source.")
    trip = _write_trip(actor, trip_id)
    if source == "demo" and not store.school(actor).is_demo:
        store.fail(403, "Simulation is available only in the permanent demo school.")
    device_hash = hashlib.sha256(device_id.encode()).hexdigest()
    sessions = store.rows("Tracking Session", actor.school_id, trip=trip.name, active=1)
    session = next(
        (
            row
            for row in sessions
            if row.user == actor.user_id
            and row.login == actor.session_id
            and row.device_hash == device_hash
            and row.source == source
        ),
        None,
    )
    if not session:
        for row in sessions:
            row.active = 0
            store.save(row)
        session = store.insert(
            "Tracking Session",
            school=actor.school_id,
            trip=trip.name,
            user=actor.user_id,
            login=actor.session_id,
            device_hash=device_hash,
            source=source,
            active=1,
            started_at=store.now(),
        )
        store.audit(actor, "Tracking device authorised", trip.name, source)
    trip.location_mode = source
    store.save(trip)
    heartbeat(actor)
    last_sequence = frappe.db.sql(
        "SELECT MAX(sequence) FROM `tabSarathy Location Sample` WHERE tracking_session=%s",
        (session.name,),
    )[0][0]
    return {
        "trackingSessionId": session.name,
        "updateSeconds": _update_seconds(),
        "staleSeconds": _stale_seconds(),
        "source": source,
        "nextSequence": int(last_sequence) + 1 if last_sequence is not None else 0,
    }


def _neighbour(trip_id, captured, before):
    found = frappe.get_all(
        SAMPLE,
        filters={"trip": trip_id, "captured_at": ["<" if before else ">=", captured]},
        fields=["name"],
        order_by="captured_at " + ("desc" if before else "asc") + ", received_at desc",
        limit_page_length=1,
    )
    return frappe.get_doc(SAMPLE, found[0].name) if found else None


def _sequence_conflict(session, sample):
    for operator, order in [("<", "desc"), (">", "asc")]:
        found = frappe.get_all(
            SAMPLE,
            filters={
                "tracking_session": session.name,
                "sequence": [operator, sample.sequence],
            },
            fields=["captured_at"],
            order_by="sequence " + order,
            limit_page_length=1,
        )
        if found:
            neighbour = _utc(found[0].captured_at)
            if (operator == "<" and neighbour > sample.captured_at) or (
                operator == ">" and neighbour < sample.captured_at
            ):
                return True
    return False


def upload(actor, trip_id, body):
    store.clean(body, "trackingSessionId", "samples")
    session_id = _id(body.get("trackingSessionId"), "trackingSessionId")
    raw = body.get("samples")
    if not isinstance(raw, list) or not 1 <= len(raw) <= 100:
        store.fail(422, "Upload between 1 and 100 GPS samples.")
    samples = [_sample(item) for item in raw]
    trip = _write_trip(actor, trip_id)
    session = store.get("Tracking Session", session_id)
    if (
        not session.active
        or session.school != actor.school_id
        or session.trip != trip.name
        or session.user != actor.user_id
        or session.login != actor.session_id
    ):
        store.fail(
            403,
            "This device session is inactive. Start a new authorised tracking session.",
        )
    if session.source == "demo" and not store.school(actor).is_demo:
        store.fail(403, "Simulation is available only in the permanent demo school.")
    result = {"accepted": [], "duplicates": [], "rejected": []}
    # Earlier samples in a batch become neighbours of later samples in the same transaction.
    for sample in sorted(samples, key=lambda item: (item.captured_at, item.sequence)):
        prior_name = frappe.db.get_value(
            SAMPLE, {"trip": trip.name, "sample_id": sample.sample_id}, "name"
        )
        if prior_name:
            prior = frappe.get_doc(SAMPLE, prior_name)
            if prior.fingerprint == sample.fingerprint:
                result["duplicates"].append(sample.sample_id)
            else:
                result["rejected"].append(
                    {
                        "sampleId": sample.sample_id,
                        "reason": "Sample ID was already used for different data.",
                    }
                )
            continue
        reason = None
        if sample.source != session.source:
            reason = "The source does not match the authorised session."
        elif sample.captured_at > store.now() + timedelta(seconds=30):
            reason = "Capture time is in the future."
        elif sample.captured_at < _utc(session.started_at) - timedelta(seconds=30):
            reason = "Capture time predates this tracking session."
        elif sample.accuracy > _max_accuracy():
            reason = "GPS accuracy is insufficient."
        elif sample.speed is not None and sample.speed > _max_speed():
            reason = "GPS speed is implausible."
        elif frappe.db.exists(
            SAMPLE, {"tracking_session": session.name, "sequence": sample.sequence}
        ):
            reason = "This sequence was already used."
        elif _sequence_conflict(session, sample):
            reason = "Sequence order conflicts with GPS capture times."
        if not reason:
            for neighbour in [
                _neighbour(trip.name, sample.captured_at, True),
                _neighbour(trip.name, sample.captured_at, False),
            ]:
                if not neighbour:
                    continue
                seconds = abs(
                    (sample.captured_at - _utc(neighbour.captured_at)).total_seconds()
                )
                metres = (
                    distance(sample, neighbour) - sample.accuracy - neighbour.accuracy
                )
                if metres > max(20, seconds * _max_speed()):
                    reason = "Movement between GPS samples is implausible."
                    break
        if reason:
            result["rejected"].append({"sampleId": sample.sample_id, "reason": reason})
            continue
        values = dict(
            school=actor.school_id,
            trip=trip.name,
            sample_id=sample.sample_id,
            tracking_session=session.name,
            sequence=sample.sequence,
            latitude=sample.latitude,
            longitude=sample.longitude,
            accuracy=sample.accuracy,
            speed=sample.speed,
            heading=sample.heading,
            source=sample.source,
            captured_at=sample.captured_at,
            received_at=store.now(),
            fingerprint=sample.fingerprint,
        )
        for field in ["speed", "heading"]:
            if frappe.get_meta(SAMPLE).has_field(field + "_known"):
                values[field + "_known"] = int(getattr(sample, field) is not None)
        store.insert("Location Sample", **values)
        result["accepted"].append(sample.sample_id)
    heartbeat(actor)
    result["lastSample"] = _sample_view(_latest(trip.name))
    result["tracking"] = view(actor, trip)
    return result


def history(actor, trip_id):
    _require_reader(actor)
    trip = store.trip(actor, trip_id)
    # Guardians receive last-known bus positions, not precise historic journeys.
    require(actor, "schoolAdmin", "fleetManager", "driver", "superAdmin")
    found = frappe.get_all(
        SAMPLE,
        filters={"school": actor.school_id, "trip": trip.name},
        fields=["name"],
        order_by="captured_at desc, received_at desc",
        limit_page_length=2000,
    )
    return {
        "tripId": trip.name,
        "samples": list(
            reversed([_sample_view(frappe.get_doc(SAMPLE, row.name)) for row in found])
        ),
    }
