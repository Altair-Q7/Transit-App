"""Shared passenger views. Database GPS history is authoritative across workers."""
from datetime import datetime, timezone
from math import cos, hypot, radians

from app.core.config import settings
from app.models.trip import TripPing, TripStatus
from app.services.eta_engine import haversine_km


def utc(value):
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value.astimezone(timezone.utc)


def stop_view(stop, lat=None, lng=None):
    return {
        'id': stop.id, 'name': stop.name, 'route_id': stop.route_id,
        'route_name': stop.route.name, 'sequence': stop.sequence,
        'latitude': stop.latitude, 'longitude': stop.longitude,
        'is_sample': stop.route.is_sample,
        'distance_km': round(haversine_km(lat, lng, stop.latitude, stop.longitude), 2) if lat is not None and lng is not None else None,
    }


def route_view(route):
    return {
        'id': route.id, 'name': route.name, 'origin': route.origin,
        'destination': route.destination, 'shape': route_shape(route),
        'is_sample': route.is_sample, 'stops': [stop_view(s) for s in route.stops],
    }


def latest_ping(db, trip_id):
    return db.query(TripPing).filter(TripPing.trip_id == trip_id).order_by(TripPing.recorded_at.desc(), TripPing.id.desc()).first()


def position_view(ping):
    if not ping:
        return None
    age = max(0, (datetime.now(timezone.utc) - utc(ping.recorded_at)).total_seconds())
    return {'latitude': ping.latitude, 'longitude': ping.longitude, 'speed_kmh': ping.speed_kmh,
            'captured_at': utc(ping.recorded_at).isoformat(), 'age_seconds': round(age, 1),
            'is_stale': age > settings.eta_gps_stale_seconds}


def progress_on_shape(latitude, longitude, shape):
    """Return distance along the closest route segment and distance away (km).

    This local projection is suitable for a city route. It is an approximate
    geometric baseline, not a traffic or schedule prediction.
    """
    scale_x = 111.32 * cos(radians(latitude))
    scale_y = 111.32
    along = 0.0
    best = (float('inf'), 0.0)
    for start, end in zip(shape, shape[1:]):
        ax, ay = (start[0] - longitude) * scale_x, (start[1] - latitude) * scale_y
        bx, by = (end[0] - longitude) * scale_x, (end[1] - latitude) * scale_y
        dx, dy = bx - ax, by - ay
        length = hypot(dx, dy)
        t = max(0, min(1, -(ax * dx + ay * dy) / (length * length))) if length else 0
        distance = hypot(ax + t * dx, ay + t * dy)
        if distance < best[0]:
            best = (distance, along + t * length)
        along += length
    return best[1], best[0]


def route_shape(route):
    return route.shape or [[s.longitude, s.latitude] for s in route.stops]


def trip_view(db, trip):
    position = position_view(latest_ping(db, trip.id)) if trip.status == TripStatus.ACTIVE else None
    next_stop = None
    if position:
        shape = route_shape(trip.route)
        along, away = progress_on_shape(position['latitude'], position['longitude'], shape)
        if away < 1:
            next_stop = next((s for s in trip.route.stops if progress_on_shape(s.latitude, s.longitude, shape)[0] >= along - 0.03), None)
    return {
        'id': trip.id, 'bus_id': trip.bus_id, 'bus_registration': trip.bus.registration_number,
        'route_id': trip.route_id, 'route_name': trip.route.name, 'destination': trip.route.destination,
        'status': trip.status.value, 'started_at': utc(trip.started_at).isoformat() if trip.started_at else None,
        'ended_at': utc(trip.ended_at).isoformat() if trip.ended_at else None,
        'is_sample': trip.route.is_sample, 'position': position,
        'next_stop': stop_view(next_stop) if next_stop else None,
    }


def incident_view(incident):
    return {'id': incident.id, 'trip_id': incident.trip_id, 'type': incident.type.value,
            'note': incident.note, 'reported_at': utc(incident.reported_at).isoformat(),
            'admin_verified': incident.admin_verified, 'work_status': incident.work_status,
            'bus_registration': incident.trip.bus.registration_number, 'route_name': incident.trip.route.name}
