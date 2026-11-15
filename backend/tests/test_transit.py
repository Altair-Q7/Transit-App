from datetime import datetime, timedelta, timezone

from app.models import TripPing
from conftest import gps_body


def test_guest_search_routes_and_unknown_trip(fleet):
    client = fleet['client']
    assert client.get('/api/v1/public/stops?q=Edappally').status_code == 200
    assert client.get('/api/v1/public/stops?q=impossible-query').json() == []
    route = client.get(f"/api/v1/public/routes/{fleet['route'].id}").json()
    assert len(route['stops']) == 2 and len(route['shape']) == 4
    assert client.get('/api/v1/public/trips/99999').status_code == 404


def test_cross_operator_trip_start_rejected(fleet):
    response = fleet['client'].post('/api/v1/trips/start', headers=fleet['crew_headers'][1], json={'bus_id': fleet['buses'][0].id, 'route_id': fleet['route'].id})
    assert response.status_code == 404


def test_other_crew_cannot_end_trip(fleet):
    assert fleet['client'].post(f"/api/v1/trips/end/{fleet['trip'].id}", headers=fleet['crew_headers'][1]).status_code == 404


def test_unknown_trip_ping_rejected(fleet):
    assert fleet['client'].post('/api/v1/trips/ping', headers=fleet['crew_headers'][0], json=gps_body(9999)).status_code == 404


def test_gps_bounds_and_future_time_rejected(fleet):
    for changes in ({'latitude': 123}, {'longitude': 999}, {'speed_kmh': -20}, {'captured_at': (datetime.now(timezone.utc) + timedelta(minutes=5)).isoformat()}):
        assert fleet['client'].post('/api/v1/trips/ping', headers=fleet['crew_headers'][0], json=gps_body(fleet['trip'].id, **changes)).status_code == 422


def test_stale_gps_cannot_create_live_eta(fleet):
    response = fleet['client'].post('/api/v1/trips/ping', headers=fleet['crew_headers'][0], json=gps_body(fleet['trip'].id, captured_at=(datetime.now(timezone.utc) - timedelta(minutes=29)).isoformat()))
    assert response.status_code == 200
    arrival = fleet['client'].get(f"/api/v1/eta/{fleet['stops'][1].id}").json()[0]
    assert arrival['eta_minutes'] is None and arrival['status'] == 'stale'
    assert arrival['confidence'] == 'unavailable'


def test_gps_deduplication_and_out_of_order_history(fleet):
    client, headers = fleet['client'], fleet['crew_headers'][0]
    now = datetime.now(timezone.utc)
    first = gps_body(fleet['trip'].id, captured_at=(now - timedelta(seconds=2)).isoformat())
    assert client.post('/api/v1/trips/ping', headers=headers, json=first).json()['status'] == 'ok'
    assert client.post('/api/v1/trips/ping', headers=headers, json=first).json()['status'] == 'duplicate'
    old = gps_body(fleet['trip'].id, latitude=10.0824, longitude=76.3460, event_id='old-point', captured_at=(now - timedelta(seconds=10)).isoformat())
    assert client.post('/api/v1/trips/ping', headers=headers, json=old).json()['status'] == 'historical'
    assert client.get(f"/api/v1/public/trips/{fleet['trip'].id}").json()['position']['latitude'] == first['latitude']
    assert fleet['db'].query(TripPing).count() == 2
    arrival = client.get(f"/api/v1/eta/{fleet['stops'][1].id}").json()[0]
    assert arrival['eta_minutes'] > 0 and arrival['confidence'] == 'approximate'


def test_passed_stop_is_excluded(fleet):
    fleet['client'].post('/api/v1/trips/ping', headers=fleet['crew_headers'][0], json=gps_body(fleet['trip'].id, latitude=10.0510, longitude=76.3158))
    assert fleet['client'].get(f"/api/v1/eta/{fleet['stops'][0].id}").json() == []


def test_complete_trip_is_idempotent_and_stops_tracking(fleet):
    client, headers = fleet['client'], fleet['crew_headers'][0]
    path = f"/api/v1/trips/end/{fleet['trip'].id}"
    assert client.post(path, headers=headers).json()['status'] == 'completed'
    assert client.post(path, headers=headers).status_code == 200
    assert client.get('/api/v1/public/trips').json() == []
    assert client.get(f"/api/v1/public/trips/{fleet['trip'].id}").json()['position'] is None
    assert client.post('/api/v1/trips/ping', headers=headers, json=gps_body(fleet['trip'].id)).status_code == 409
    started = client.post('/api/v1/trips/start', headers=headers, json={'bus_id': fleet['buses'][0].id, 'route_id': fleet['route'].id})
    assert started.status_code == 200
    assert client.post('/api/v1/trips/start', headers=headers, json={'bus_id': fleet['buses'][0].id, 'route_id': fleet['route'].id}).status_code == 409


def test_incident_tenant_isolation_and_public_lifecycle(fleet):
    client = fleet['client']
    incident = client.post('/api/v1/trips/incident', headers=fleet['crew_headers'][0], json={'trip_id': fleet['trip'].id, 'type': 'breakdown', 'note': 'Engine needs inspection'}).json()
    assert client.get('/api/v1/public/alerts').json() == []
    path = f"/api/v1/admin/incidents/{incident['id']}"
    assert client.post(path + '/verify', headers=fleet['operator_headers'][1]).status_code == 404
    assert client.patch(path, headers=fleet['operator_headers'][1], json={'work_status': 'resolved'}).status_code == 404
    assert client.post(path + '/verify', headers=fleet['operator_headers'][0]).status_code == 200
    assert len(client.get('/api/v1/public/alerts').json()) == 1
    assert client.patch(path, headers=fleet['operator_headers'][0], json={'work_status': 'in_progress'}).json()['work_status'] == 'in_progress'
    assert client.patch(path, headers=fleet['operator_headers'][0], json={'work_status': 'resolved'}).status_code == 200
    assert client.get('/api/v1/public/alerts').json() == []


def test_real_auth_and_provisioned_crew(fleet):
    client = fleet['client']
    login = client.post('/api/v1/auth/operator/login', data={'username': 'operator1@example.com', 'password': 'test-password'})
    assert login.status_code == 200
    headers = {'Authorization': 'Bearer ' + login.json()['access_token']}
    created = client.post('/api/v1/crew', headers=headers, json={'name': 'New Driver', 'phone': '9999000099', 'password': 'new-password'})
    assert created.status_code == 200
    crew = client.post('/api/v1/auth/crew/login', json={'phone': '9999000099', 'password': 'new-password'})
    assert crew.status_code == 200
    assignments = client.get('/api/v1/crew/assignments', headers={'Authorization': 'Bearer ' + crew.json()['access_token']}).json()
    assert len(assignments['buses']) == 1 and assignments['crew_name'] == 'New Driver'
    assert client.post('/api/v1/auth/crew/login', json={'phone': '9999000099', 'password': 'wrong-password'}).status_code == 401


def test_optional_geo_service_fails_clearly_without_key(fleet):
    assert fleet['client'].get('/api/v1/geo/search?q=Aluva').status_code == 503


def test_approaching_stop_is_not_marked_departed(fleet):
    fleet['client'].post('/api/v1/trips/ping', headers=fleet['crew_headers'][0], json=gps_body(
        fleet['trip'].id, latitude=10.0263, longitude=76.3075))
    arrival = fleet['client'].get(f"/api/v1/eta/{fleet['stops'][1].id}").json()[0]
    assert arrival['status'] == 'tracking'
    assert arrival['eta_minutes'] > 0


def test_nonfinite_json_input_cannot_corrupt_public_arrivals(fleet):
    for value in ('NaN', 'Infinity', float('nan')):
        response = fleet['client'].post('/api/v1/trips/ping', headers=fleet['crew_headers'][0], json=gps_body(
            fleet['trip'].id, latitude=value)) if isinstance(value, str) else fleet['client'].post(
                '/api/v1/trips/ping', headers={**fleet['crew_headers'][0], 'Content-Type': 'application/json'},
                content='{"trip_id":1,"latitude":NaN,"longitude":76,"captured_at":"2026-11-15T00:00:00Z","event_id":"invalid"}')
        assert response.status_code == 422
    assert fleet['client'].get(f"/api/v1/eta/{fleet['stops'][1].id}").status_code == 200
