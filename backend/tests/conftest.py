import os
os.environ.update(DATABASE_URL='sqlite://', STORAGE_BACKEND='memory', AUTO_CREATE_TABLES='false', ENV='development', SECRET_KEY='test-only-secret-key-with-at-least-32-characters')

import pytest
from datetime import datetime, timedelta, timezone
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, event
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool

from app.core.security import create_access_token, hash_password
from app.db.session import Base, get_db
from app.main import app
from app.models import Bus, Crew, Operator, Route, Stop, Trip, TripStatus
from app.services.redis_client import get_redis


@pytest.fixture
def fleet():
    engine = create_engine('sqlite://', connect_args={'check_same_thread': False}, poolclass=StaticPool)
    event.listen(engine, 'connect', lambda connection, _: connection.execute('PRAGMA foreign_keys=ON'))
    Base.metadata.create_all(engine)
    get_redis.cache_clear()
    with Session(engine) as db:
        operators = [Operator(name=f'Fleet {i}', email=f'operator{i}@example.com', hashed_password=hash_password('test-password')) for i in (1, 2)]
        db.add_all(operators)
        db.flush()
        crews = [Crew(operator_id=o.id, name=f'Crew {i}', phone=f'999900000{i}', hashed_password=hash_password('test-password')) for i, o in enumerate(operators, 1)]
        buses = [Bus(operator_id=o.id, registration_number=f'TEST-{i}') for i, o in enumerate(operators, 1)]
        route = Route(operator_id=operators[0].id, name='Aluva → Edappally', origin='Aluva', destination='Edappally', shape=[[76.3495, 10.1096], [76.3460, 10.0824], [76.3158, 10.0510], [76.3072, 10.0254]])
        db.add_all([*crews, *buses, route])
        db.flush()
        stops = [Stop(route_id=route.id, name=name, sequence=i, latitude=lat, longitude=lng) for i, (name, lat, lng) in enumerate([('Aluva', 10.1096, 76.3495), ('Edappally', 10.0254, 76.3072)])]
        trip = Trip(bus_id=buses[0].id, route_id=route.id, crew_id=crews[0].id, status=TripStatus.ACTIVE, started_at=datetime.now(timezone.utc) - timedelta(hours=1))
        db.add_all([*stops, trip])
        db.commit()
        def override():
            yield db
        app.dependency_overrides[get_db] = override
        with TestClient(app) as client:
            yield {'db': db, 'client': client, 'operators': operators, 'crews': crews, 'buses': buses, 'route': route, 'stops': stops, 'trip': trip,
                   'crew_headers': [{'Authorization': 'Bearer ' + create_access_token(str(c.id), 'crew', {'operator_id': c.operator_id})} for c in crews],
                   'operator_headers': [{'Authorization': 'Bearer ' + create_access_token(str(o.id), 'operator')} for o in operators]}
        app.dependency_overrides.clear()
    engine.dispose()


def gps_body(trip_id, **overrides):
    return {'trip_id': trip_id, 'latitude': 10.1096, 'longitude': 76.3495, 'speed_kmh': 30,
            'captured_at': datetime.now(timezone.utc).isoformat(), 'event_id': 'point-1', **overrides}
