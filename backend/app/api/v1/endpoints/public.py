"""Guest passenger reads: no passenger account or fake arrival values."""
from fastapi import APIRouter, Depends, HTTPException, Query, Request
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.rate_limit import enforce_rate_limit
from app.db.session import get_db
from app.models.fleet import Route, Stop
from app.models.trip import Incident, Trip, TripStatus
from app.services.transit import incident_view, route_view, stop_view, trip_view
from app.services.eta_engine import haversine_km
from app.api.v1.endpoints.eta import arrivals_for_stop

router = APIRouter(prefix='/public', tags=['passengers'])


async def limit(request: Request):
    await enforce_rate_limit(request, settings.rate_limit_default, 'public')


router.dependencies = [Depends(limit)]


@router.get('/stops')
def stops(q: str = Query(default='', max_length=100), lat: float | None = Query(default=None, ge=-90, le=90),
          lng: float | None = Query(default=None, ge=-180, le=180), db: Session = Depends(get_db)):
    query = db.query(Stop).join(Route)
    if q.strip():
        pattern = f'%{q.strip()}%'
        query = query.filter(or_(Stop.name.ilike(pattern), Route.name.ilike(pattern), Route.destination.ilike(pattern)))
    candidates = query.order_by(Stop.name).all() if lat is not None and lng is not None else query.order_by(Stop.name).limit(500).all()
    result = [stop_view(s, lat, lng) for s in candidates]
    if lat is not None and lng is not None:
        result.sort(key=lambda s: s['distance_km'])
    return result[:500]


@router.get('/routes')
def routes(q: str = Query(default='', max_length=100), db: Session = Depends(get_db)):
    query = db.query(Route)
    if q.strip():
        query = query.filter(or_(Route.name.ilike(f'%{q.strip()}%'), Route.origin.ilike(f'%{q.strip()}%'), Route.destination.ilike(f'%{q.strip()}%')))
    return [route_view(r) for r in query.order_by(Route.name).limit(200).all()]


@router.get('/routes/{route_id}')
def route_detail(route_id: int, db: Session = Depends(get_db)):
    route = db.get(Route, route_id)
    if not route:
        raise HTTPException(404, 'Route not found')
    return route_view(route)


@router.get('/trips')
def trips(route_id: int | None = None, db: Session = Depends(get_db)):
    query = db.query(Trip).filter(Trip.status == TripStatus.ACTIVE)
    if route_id is not None:
        query = query.filter(Trip.route_id == route_id)
    return [trip_view(db, t) for t in query.order_by(Trip.started_at.desc()).limit(200).all()]


@router.get('/trips/{trip_id}')
def trip_detail(trip_id: int, db: Session = Depends(get_db)):
    trip = db.get(Trip, trip_id)
    if not trip:
        raise HTTPException(404, 'Trip not found')
    return trip_view(db, trip)


@router.get('/alerts')
def alerts(db: Session = Depends(get_db)):
    return [incident_view(i) for i in db.query(Incident).filter(Incident.admin_verified.is_(True), Incident.work_status != 'resolved').order_by(Incident.reported_at.desc()).limit(100).all()]


@router.get('/config')
def app_configuration():
    return {'app_name': settings.app_name, 'demo_mode': settings.demo_mode,
            'capabilities': {'place_search': bool(settings.geoapify_api_key),
                             'walking_directions': bool(settings.geoapify_api_key)}}


@router.get('/stops/{stop_id}')
def stop_detail(stop_id: int, db: Session = Depends(get_db)):
    stop = db.get(Stop, stop_id)
    if not stop:
        raise HTTPException(404, 'Stop not found')
    return stop_view(stop)


@router.get('/journeys')
def journeys(from_stop_id: int = Query(gt=0), to_stop_id: int = Query(gt=0), db: Session = Depends(get_db)):
    origin, destination = db.get(Stop, from_stop_id), db.get(Stop, to_stop_id)
    if not origin or not destination:
        raise HTTPException(404, 'Origin or destination stop not found')
    if origin.id == destination.id:
        return []

    def same_place(candidate, selected):
        distance = haversine_km(candidate.latitude, candidate.longitude, selected.latitude, selected.longitude)
        return distance < 0.08 or (distance < 0.25 and candidate.name.casefold().strip() == selected.name.casefold().strip())

    results = []
    for route in db.query(Route).order_by(Route.name).all():
        ordered = list(route.stops)
        board = [(index, stop) for index, stop in enumerate(ordered) if same_place(stop, origin)]
        alight = [(index, stop) for index, stop in enumerate(ordered) if same_place(stop, destination)]
        match = next(((a, start, b, end) for a, start in board for b, end in alight if b > a), None)
        if not match:
            continue
        start_index, start, end_index, end = match
        results.append({'route': route_view(route), 'from_stop': stop_view(start), 'to_stop': stop_view(end),
                        'stop_count': end_index - start_index, 'arrivals': arrivals_for_stop(db, start)})
    return results
