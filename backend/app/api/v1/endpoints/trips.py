"""Crew mutations always resolve ownership before changing a trip."""
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import get_current_crew
from app.db.session import get_db
from app.models.fleet import Bus, Route
from app.models.operator import Crew
from app.models.trip import Incident, IncidentType, Trip, TripPing, TripStatus
from app.schemas.schemas import GpsPing, IncidentReport, TripStart
from app.services import redis_client
from app.services.transit import incident_view, latest_ping, trip_view, utc
from app.services.ws_manager import manager

router = APIRouter(prefix='/trips', tags=['trips'])


def owned_trip(db, trip_id, crew):
    trip = db.query(Trip).filter(Trip.id == trip_id).with_for_update().first()
    if not trip or trip.crew_id != crew.id or trip.bus.operator_id != crew.operator_id or trip.route.operator_id != crew.operator_id:
        raise HTTPException(404, 'Trip not found')
    return trip


@router.post('/start')
def start_trip(payload: TripStart, crew: Crew = Depends(get_current_crew), db: Session = Depends(get_db)):
    # Locking the shared bus and crew serializes competing starts in MariaDB.
    db.query(Crew).filter(Crew.id == crew.id).with_for_update().first()
    bus = db.query(Bus).filter(Bus.id == payload.bus_id, Bus.operator_id == crew.operator_id, Bus.active.is_(True)).with_for_update().first()
    route = db.query(Route).filter(Route.id == payload.route_id, Route.operator_id == crew.operator_id).with_for_update().first()
    if not bus or not route:
        raise HTTPException(404, 'Bus or route not found in your fleet')
    if db.query(Trip).filter(Trip.status == TripStatus.ACTIVE, or_(Trip.bus_id == bus.id, Trip.crew_id == crew.id)).first():
        raise HTTPException(409, 'This bus or crew already has an active trip')
    trip = Trip(bus_id=bus.id, route_id=route.id, crew_id=crew.id, status=TripStatus.ACTIVE, started_at=datetime.now(timezone.utc))
    db.add(trip)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, 'This bus or crew already has an active trip')
    return trip_view(db, trip)


@router.post('/end/{trip_id}')
async def end_trip(trip_id: int, crew: Crew = Depends(get_current_crew), db: Session = Depends(get_db)):
    trip = owned_trip(db, trip_id, crew)
    if trip.status != TripStatus.COMPLETED:
        if trip.status != TripStatus.ACTIVE:
            raise HTTPException(409, 'Trip is not active')
        trip.status = TripStatus.COMPLETED
        trip.ended_at = datetime.now(timezone.utc)
        db.commit()
    await redis_client.clear_live_position(trip.id)
    await manager.broadcast(trip.id, {'trip_id': trip.id, 'status': 'completed', 'position': None})
    return trip_view(db, trip)


@router.post('/ping')
async def gps_ping(payload: GpsPing, crew: Crew = Depends(get_current_crew), db: Session = Depends(get_db)):
    trip = owned_trip(db, payload.trip_id, crew)
    if db.query(TripPing).filter_by(trip_id=trip.id, event_id=payload.event_id).first():
        return {'status': 'duplicate'}
    if trip.status != TripStatus.ACTIVE:
        raise HTTPException(409, 'Trip is no longer active')
    now = datetime.now(timezone.utc)
    age = (now - payload.captured_at).total_seconds()
    if age < -30 or age > 86400 or payload.captured_at < utc(trip.started_at):
        raise HTTPException(422, 'GPS capture time must fall within the active trip and the last 24 hours')
    previous = latest_ping(db, trip.id)
    historical = previous is not None and payload.captured_at <= utc(previous.recorded_at)
    ping = TripPing(trip_id=trip.id, event_id=payload.event_id, latitude=payload.latitude,
                    longitude=payload.longitude, speed_kmh=payload.speed_kmh, recorded_at=payload.captured_at)
    db.add(ping)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if db.query(TripPing).filter_by(trip_id=trip.id, event_id=payload.event_id).first():
            return {'status': 'duplicate'}
        raise
    if not historical:
        await redis_client.set_live_position(trip.id, ping.latitude, ping.longitude, ping.speed_kmh, utc(ping.recorded_at).isoformat())
        await manager.broadcast(trip.id, trip_view(db, trip))
    return {'status': 'historical' if historical else 'ok'}


@router.post('/incident')
def report_incident(payload: IncidentReport, crew: Crew = Depends(get_current_crew), db: Session = Depends(get_db)):
    trip = owned_trip(db, payload.trip_id, crew)
    if trip.status != TripStatus.ACTIVE:
        raise HTTPException(409, 'Only active trips can report incidents')
    incident = Incident(trip_id=trip.id, type=IncidentType(payload.type), note=payload.note)
    db.add(incident)
    db.commit()
    return incident_view(incident)


@router.get('/{trip_id}/live')
def get_live_position(trip_id: int, db: Session = Depends(get_db)):
    trip = db.get(Trip, trip_id)
    if not trip:
        raise HTTPException(404, 'Trip not found')
    return trip_view(db, trip)
