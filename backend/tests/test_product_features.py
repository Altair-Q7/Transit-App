from app.models import Bus, Crew, Operator, Route, Stop, Trip
from app.core.security import hash_password
from app.cli import seed_demo


def test_public_journeys_respect_direction_and_unknown_stops(fleet):
    client = fleet['client']
    origin, destination = [stop.id for stop in fleet['stops']]
    response = client.get(f'/api/v1/public/journeys?from_stop_id={origin}&to_stop_id={destination}')
    assert response.status_code == 200
    journey = response.json()[0]
    assert journey['from_stop']['id'] == origin
    assert journey['to_stop']['id'] == destination
    assert journey['stop_count'] == 1
    assert journey['route']['id'] == fleet['route'].id
    assert client.get(f'/api/v1/public/journeys?from_stop_id={destination}&to_stop_id={origin}').json() == []
    assert client.get(f'/api/v1/public/journeys?from_stop_id=999999&to_stop_id={origin}').status_code == 404


def test_fleet_overview_and_bus_edits_are_operator_scoped(fleet):
    client, owner, other = fleet['client'], fleet['operator_headers'][0], fleet['operator_headers'][1]
    result = client.get('/api/v1/admin/fleet', headers=owner).json()
    assert len(result['buses']) == len(result['routes']) == len(result['crew']) == len(result['active_trips']) == 1
    bus_id = fleet['buses'][0].id
    assert client.patch(f'/api/v1/buses/{bus_id}', headers=other, json={'capacity': 30}).status_code == 404
    assert client.patch(f'/api/v1/buses/{bus_id}', headers=owner, json={'active': False}).status_code == 409
    assert client.patch(f'/api/v1/buses/{bus_id}', headers=owner, json={'capacity': 30}).json()['capacity'] == 30
    assert client.patch(f'/api/v1/buses/{bus_id}', headers=owner, json={'capacity': None}).status_code == 422
    duplicate = client.post('/api/v1/buses', headers=owner, json={'registration_number': fleet['buses'][0].registration_number})
    assert duplicate.status_code == 409


def test_route_edit_rejects_active_trips_and_preserves_physical_stop_ids(fleet):
    client, owner = fleet['client'], fleet['operator_headers'][0]
    payload = {'name': 'Updated route', 'origin': 'Aluva', 'destination': 'Edappally',
               'stops': [{'name': stop.name + ' renamed', 'sequence': stop.sequence,
                          'latitude': stop.latitude, 'longitude': stop.longitude} for stop in fleet['stops']]}
    route_id = fleet['route'].id
    assert client.put(f'/api/v1/routes/{route_id}', headers=owner, json=payload).status_code == 409
    client.post(f"/api/v1/trips/end/{fleet['trip'].id}", headers=fleet['crew_headers'][0])
    response = client.put(f'/api/v1/routes/{route_id}', headers=owner, json=payload)
    assert response.status_code == 200
    assert [stop['id'] for stop in response.json()['stops']] == [stop.id for stop in fleet['stops']]
    assert response.json()['name'] == 'Updated route'
    # Clearing an old road shape still exposes the ordered stop-to-stop path
    # used by ETA, so passenger and crew maps draw the same route.
    assert response.json()['shape'] == [[stop.longitude, stop.latitude] for stop in fleet['stops']]


def test_new_route_is_immediately_searchable(fleet):
    payload = {'name': 'New service', 'origin': 'First', 'destination': 'Second',
               'stops': [{'name': 'First', 'sequence': 0, 'latitude': 10, 'longitude': 76},
                         {'name': 'Second', 'sequence': 1, 'latitude': 10.1, 'longitude': 76.1}]}
    response = fleet['client'].post('/api/v1/routes', headers=fleet['operator_headers'][0], json=payload)
    assert response.status_code == 200
    assert len(response.json()['stops']) == 2
    expected_shape = [[76, 10], [76.1, 10.1]]
    assert response.json()['shape'] == expected_shape
    public_route = fleet['client'].get(f"/api/v1/public/routes/{response.json()['id']}")
    assert public_route.json()['shape'] == expected_shape
    assert len(fleet['client'].get('/api/v1/public/stops?q=First').json()) == 1


def test_crew_password_edit_requires_current_operator(fleet):
    client = fleet['client']
    path = f"/api/v1/crew/{fleet['crews'][0].id}"
    assert client.patch(path, headers=fleet['operator_headers'][1], json={'name': 'Changed'}).status_code == 404
    result = client.patch(path, headers=fleet['operator_headers'][0], json={'name': 'Changed', 'password': 'a-new-password'})
    assert result.status_code == 200 and 'password' not in result.json()
    assert client.post('/api/v1/auth/crew/login', json={'phone': fleet['crews'][0].phone, 'password': 'a-new-password'}).status_code == 200
    assert client.post('/api/v1/auth/crew/login', json={'phone': fleet['crews'][0].phone, 'password': 'test-password'}).status_code == 401


def test_public_config_never_contains_demo_secret(fleet):
    response = fleet['client'].get('/api/v1/public/config')
    assert response.status_code == 200
    assert response.json() == {'app_name': 'Sarathy', 'demo_mode': False,
                               'capabilities': {'place_search': False, 'walking_directions': False}}


def test_demo_seed_creates_three_accounts_repeatably_without_live_locations(fleet, monkeypatch):
    # Use this fixture's isolated database, after removing only its synthetic fleet.
    db = fleet['db']
    db.query(Trip).delete()
    db.query(Stop).delete()
    db.query(Route).delete()
    db.query(Bus).delete()
    db.query(Crew).delete()
    db.query(Operator).delete()
    db.commit()

    class BorrowedSession:
        def __enter__(self): return db
        def __exit__(self, *args): pass

    monkeypatch.setattr(seed_demo, 'SessionLocal', BorrowedSession)
    monkeypatch.setattr(seed_demo.settings, 'enable_demo_accounts', True)
    monkeypatch.setattr(seed_demo.settings, 'demo_account_password', 'sample-secure-password')
    seed_demo.seed_demo()
    seed_demo.seed_demo()
    assert db.query(Operator).count() == 1
    assert db.query(Crew).count() == 2
    assert db.query(Route).count() == db.query(Bus).count() == 2
    assert db.query(Trip).count() == 0
    operator_login = fleet['client'].post('/api/v1/auth/operator/login', data={'username': seed_demo.OPERATOR_EMAIL, 'password': 'sample-secure-password'})
    assert operator_login.status_code == 200
    for phone in seed_demo.CREW_PHONES:
        assert fleet['client'].post('/api/v1/auth/crew/login', json={'phone': phone, 'password': 'sample-secure-password'}).status_code == 200
