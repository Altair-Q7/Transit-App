"""Freshness-aware approximate arrivals along the operator's route geometry."""
from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.rate_limit import enforce_rate_limit
from app.db.session import get_db
from app.models.fleet import Stop
from app.models.trip import Trip, TripStatus
from app.services.transit import latest_ping, position_view, progress_on_shape, route_shape

router = APIRouter(prefix='/eta', tags=['eta'])


@router.get('/{stop_id}')
async def get_eta_for_stop(stop_id: int, request: Request, db: Session = Depends(get_db)):
    await enforce_rate_limit(request, settings.rate_limit_default, 'eta')
    stop = db.get(Stop, stop_id)
    if not stop:
        raise HTTPException(404, 'Stop not found')
    return arrivals_for_stop(db, stop)


def arrivals_for_stop(db: Session, stop: Stop):
    results = []
    shape = route_shape(stop.route)
    stop_along, _ = progress_on_shape(stop.latitude, stop.longitude, shape)
    for trip in db.query(Trip).filter(Trip.route_id == stop.route_id, Trip.status == TripStatus.ACTIVE).all():
        position = position_view(latest_ping(db, trip.id))
        distance = eta = None
        status = 'unavailable'
        if position:
            along, away = progress_on_shape(position['latitude'], position['longitude'], shape)
            if away <= 1 and along > stop_along + 0.05:
                continue  # This bus has passed this stop in this route direction.
            status = 'stale' if position['is_stale'] else 'unavailable'
            if not position['is_stale'] and away <= 1:
                distance = max(0, stop_along - along)
                speed = position['speed_kmh']
                effective = 0.7 * speed + 0.3 * 28 if speed and speed > 3 else 28
                eta = round(distance / max(effective, 1) * 60, 1)
                status = 'tracking'
        results.append({'trip_id': trip.id, 'stop_id': stop.id, 'bus_registration': trip.bus.registration_number,
                        'route_name': trip.route.name, 'eta_minutes': eta,
                        'distance_km': round(distance, 2) if distance is not None else None,
                        'confidence': 'approximate' if eta is not None else 'unavailable', 'status': status,
                        'captured_at': position['captured_at'] if position else None})
    results.sort(key=lambda r: r['eta_minutes'] if r['eta_minutes'] is not None else float('inf'))
    return results
