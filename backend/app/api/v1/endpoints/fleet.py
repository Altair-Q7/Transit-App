"""Operator-scoped fleet editing. Passenger stop IDs survive ordinary route edits."""
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import get_current_operator
from app.db.session import get_db
from app.models.fleet import Bus, Route, Stop
from app.models.operator import Crew, Operator
from app.models.passenger import Ad, StopSearchLog
from app.models.trip import Trip, TripStatus
from app.schemas.schemas import BusCreate, BusOut, BusUpdate, RouteCreate
from app.services.eta_engine import haversine_km
from app.services.transit import route_view, trip_view

router = APIRouter(tags=["fleet"])


def commit_unique(db):
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "The registration number or phone is already in use")


@router.post("/buses", response_model=BusOut)
def add_bus(payload: BusCreate, operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    bus = Bus(operator_id=operator.id, **payload.model_dump())
    db.add(bus)
    commit_unique(db)
    return bus


@router.get("/buses", response_model=list[BusOut])
def list_buses(operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    return db.query(Bus).filter(Bus.operator_id == operator.id).order_by(Bus.registration_number).all()


@router.patch("/buses/{bus_id}", response_model=BusOut)
def update_bus(bus_id: int, payload: BusUpdate, operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    bus = db.query(Bus).filter_by(id=bus_id, operator_id=operator.id).with_for_update().first()
    if not bus:
        raise HTTPException(404, "Bus not found")
    if payload.active is False and db.query(Trip).filter_by(bus_id=bus.id, status=TripStatus.ACTIVE).first():
        raise HTTPException(409, "Complete the active trip before taking this bus out of service")
    for key, value in payload.model_dump(exclude_unset=True).items():
        if value is None:
            raise HTTPException(422, "Bus fields cannot be null")
        setattr(bus, key, value)
    commit_unique(db)
    return bus


@router.post("/routes")
def create_route(payload: RouteCreate, operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    route = Route(operator_id=operator.id, name=payload.name, origin=payload.origin,
                  destination=payload.destination, shape=payload.shape)
    db.add(route)
    db.flush()
    for stop in payload.stops:
        route.stops.append(Stop(**stop.model_dump()))
    db.commit()
    return route_view(route)


@router.get("/routes")
def list_routes(operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    return [route_view(route) for route in db.query(Route).filter_by(operator_id=operator.id).order_by(Route.name).all()]


@router.put("/routes/{route_id}")
def update_route(route_id: int, payload: RouteCreate, operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    route = db.query(Route).filter_by(id=route_id, operator_id=operator.id).with_for_update().first()
    if not route:
        raise HTTPException(404, "Route not found")
    if db.query(Trip).filter_by(route_id=route.id, status=TripStatus.ACTIVE).first():
        raise HTTPException(409, "Complete active trips before changing this route")
    route.name, route.origin, route.destination = payload.name, payload.origin, payload.destination
    route.shape = payload.shape
    remaining = list(route.stops)
    for incoming in payload.stops:
        # Match a physical stop, including a renamed stop. A new place gets a new
        # ID rather than silently moving a passenger's saved stop elsewhere.
        existing = next((stop for stop in remaining if haversine_km(
            stop.latitude, stop.longitude, incoming.latitude, incoming.longitude) < 0.02), None)
        if existing is not None:
            remaining.remove(existing)
            for field, value in incoming.model_dump().items():
                setattr(existing, field, value)
        else:
            route.stops.append(Stop(**incoming.model_dump()))
    for old_stop in remaining:
        db.query(StopSearchLog).filter_by(stop_id=old_stop.id).update({"stop_id": None})
        db.query(Ad).filter_by(target_stop_id=old_stop.id).update({"target_stop_id": None})
        db.delete(old_stop)
    db.commit()
    db.expire(route, ["stops"])
    return route_view(route)


@router.get("/admin/fleet")
def fleet_overview(operator: Operator = Depends(get_current_operator), db: Session = Depends(get_db)):
    buses = db.query(Bus).filter_by(operator_id=operator.id).order_by(Bus.registration_number).all()
    routes = db.query(Route).filter_by(operator_id=operator.id).order_by(Route.name).all()
    crew = db.query(Crew).filter_by(operator_id=operator.id).order_by(Crew.name).all()
    active = db.query(Trip).join(Bus).filter(Bus.operator_id == operator.id, Trip.status == TripStatus.ACTIVE).all()
    return {
        "buses": [{"id": bus.id, "registration_number": bus.registration_number,
                   "capacity": bus.capacity, "active": bus.active} for bus in buses],
        "routes": [route_view(route) for route in routes],
        "crew": [{"id": member.id, "name": member.name, "phone": member.phone, "role": member.role} for member in crew],
        "active_trips": [trip_view(db, trip) for trip in active],
    }
