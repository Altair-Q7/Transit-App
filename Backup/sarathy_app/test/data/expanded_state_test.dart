import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarathy_app/data/api_client.dart';
import 'package:sarathy_app/data/app_controller.dart';
import 'package:sarathy_app/data/location_service.dart';
import 'package:sarathy_app/data/models.dart';
import 'package:sarathy_app/data/preferences.dart';

const server = 'https://demo.example/api/v1';
Map<String, dynamic> stop(int id, String name, int sequence) => {
  'id': id,
  'name': name,
  'route_id': 1,
  'route_name': 'Aluva → Edappally',
  'sequence': sequence,
  'latitude': 10.1 - sequence * .01,
  'longitude': 76.3,
  'is_sample': true,
};
Map<String, dynamic> route() => {
  'id': 1,
  'name': 'Aluva → Edappally',
  'origin': 'Aluva',
  'destination': 'Edappally',
  'shape': [
    [76.3, 10.1],
    [76.3, 10.07],
  ],
  'is_sample': true,
  'stops': [stop(1, 'Aluva', 0), stop(2, 'Edappally', 3)],
};
TransitTrip activeTrip() => TransitTrip.fromJson({
  'id': 10,
  'bus_id': 1,
  'route_id': 1,
  'bus_registration': 'SAMPLE-01',
  'route_name': 'Aluva → Edappally',
  'destination': 'Edappally',
  'status': 'active',
  'started_at': DateTime.now()
      .toUtc()
      .subtract(const Duration(minutes: 1))
      .toIso8601String(),
});

class ControlledLocation extends LocationService {
  Completer<void>? permission;
  Completer<Position>? fix;
  final events = StreamController<Position>.broadcast();
  @override
  Future<void> ensurePermission() => permission?.future ?? Future<void>.value();
  @override
  Future<Position> current() => fix?.future ?? Future.value(position());
  @override
  Stream<Position> stream() => events.stream;
}

Position position() => Position(
  latitude: 10.1,
  longitude: 76.3,
  timestamp: DateTime.now().toUtc(),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 1,
  heading: 0,
  headingAccuracy: 1,
  speed: 0,
  speedAccuracy: 1,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<AppController> controller(
    http.Client client, {
    LocationService? location,
  }) async => AppController(
    api: ApiClient(client: client, baseUrl: server, retryDelay: Duration.zero),
    preferences: await AppPreferences.load(),
    location: location,
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'public calls remain anonymous when a staff user is signed in',
    () async {
      final api = ApiClient(
        baseUrl: server,
        client: MockClient((request) async {
          expect(request.headers.containsKey('Authorization'), isFalse);
          return http.Response('[]', 200);
        }),
      )..token = 'private-staff-token';
      await api.get('public/stops');
      await api.get('eta/1');
      api.close();
    },
  );

  test(
    'safe reads retry once while mutations are never repeated automatically',
    () async {
      final methods = <String>[];
      final api = ApiClient(
        baseUrl: server,
        retryDelay: Duration.zero,
        client: MockClient((request) async {
          methods.add(request.method);
          if (methods.length == 1 || request.method == 'POST') {
            throw http.ClientException('offline');
          }
          return http.Response('[]', 200);
        }),
      );
      await api.get('public/stops');
      await expectLater(
        api.post('trips/start', {'bus_id': 1, 'route_id': 1}),
        throwsA(isA<ApiException>()),
      );
      expect(methods, ['GET', 'GET', 'POST']);
      api.close();
    },
  );

  test(
    'offline startup restores reference data with timestamp and never invents live positions',
    () async {
      final prefs = await AppPreferences.load();
      final fetchedAt = DateTime.now().toUtc().subtract(
        const Duration(days: 1),
      );
      await prefs.savePublicCache(server, {
        'stops': [stop(1, 'Aluva', 0)],
        'routes': [route()],
        'alerts': [],
      }, fetchedAt);
      final app = await controller(
        MockClient((_) async => throw http.ClientException('offline')),
      );
      expect(app.stops.single.name, 'Aluva');
      expect(app.routes.single.name, 'Aluva → Edappally');
      expect(app.lastUpdated, fetchedAt);
      expect(app.isOffline, isTrue);
      expect(app.trips, isEmpty);
      await app.refreshHome();
      expect(app.hasCachedData, isTrue);
      expect(app.stops, hasLength(1));
      expect(app.error, isNotNull);
      final other = AppController(
        api: ApiClient(baseUrl: 'https://other.example/api/v1'),
        preferences: prefs,
      );
      expect(other.stops, isEmpty);
      expect(other.hasCachedData, isFalse);
      app.dispose();
      other.dispose();
    },
  );

  test(
    'journey search preserves stop identities and forward route geometry',
    () async {
      final app = await controller(
        MockClient((request) async {
          expect(request.url.queryParameters, {
            'from_stop_id': '1',
            'to_stop_id': '2',
          });
          return http.Response(
            jsonEncode([
              {
                'route': route(),
                'from_stop': stop(1, 'Aluva', 0),
                'to_stop': stop(2, 'Edappally', 3),
                'stop_count': 3,
                'arrivals': [],
              },
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final results = await app.findJourneys(1, 2);
      expect(results.single.fromStop.id, 1);
      expect(results.single.toStop.id, 2);
      expect(results.single.stopCount, 3);
      expect(results.single.route.shape.first.longitude, 76.3);
      app.dispose();
    },
  );

  test(
    'operator bus and route mutations send the backend contract then refresh fleet',
    () async {
      final requests = <http.Request>[];
      final app = await controller(
        MockClient((request) async {
          requests.add(request);
          if (request.method != 'GET') return http.Response('{}', 200);
          if (request.url.path.endsWith('incidents')) {
            return http.Response('[]', 200);
          }
          if (request.url.path.endsWith('stats')) {
            return http.Response('{"fleet_size":1}', 200);
          }
          return http.Response(
            jsonEncode({
              'buses': [
                {
                  'id': 1,
                  'registration_number': 'KL-01',
                  'capacity': 40,
                  'active': true,
                },
              ],
              'routes': [route()],
              'crew': [],
              'active_trips': [],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      app.role = 'operator';
      app.api.token = 'operator-token';
      await app.updateBus(1, capacity: 40, active: false);
      await app.saveRoute(
        id: 1,
        name: 'Route',
        origin: 'A',
        destination: 'B',
        stops: [
          const RouteStopInput(
            name: 'A',
            point: GeoPoint(10.1, 76.3),
            sequence: 0,
          ),
          const RouteStopInput(
            name: 'B',
            point: GeoPoint(10.2, 76.4),
            sequence: 1,
          ),
        ],
      );
      final patch = requests.firstWhere((r) => r.method == 'PATCH');
      expect(jsonDecode(patch.body), {'capacity': 40, 'active': false});
      final put = requests.firstWhere((r) => r.method == 'PUT');
      expect(jsonDecode(put.body)['stops'][1]['longitude'], 76.4);
      expect(app.operatorVehicles.single.capacity, 40);
      app.dispose();
    },
  );

  test(
    'logout during a location permission prompt cannot resume sharing',
    () async {
      final location = ControlledLocation()..permission = Completer<void>();
      final app = await controller(
        MockClient((_) async => throw StateError('No request expected')),
        location: location,
      );
      app.role = 'crew';
      app.crewId = 1;
      app.api.token = 'token';
      app.activeTrip = activeTrip();
      final sharing = app.startSharing();
      await Future<void>.delayed(Duration.zero);
      await app.logout();
      location.permission!.complete();
      await sharing;
      expect(app.sharing, isFalse);
      expect(location.events.hasListener, isFalse);
      expect(app.crewLocation, isNull);
      app.dispose();
      await location.events.close();
    },
  );

  test('logout during trip permission cannot create a server trip', () async {
    var requests = 0;
    final location = ControlledLocation()..permission = Completer<void>();
    final app = await controller(
      MockClient((_) async {
        requests++;
        return http.Response('{}', 200);
      }),
      location: location,
    );
    app.role = 'crew';
    app.crewId = 1;
    app.api.token = 'token';
    final starting = app.startTrip(1, 1);
    await Future<void>.delayed(Duration.zero);
    await app.logout();
    location.permission!.complete();
    await starting;
    expect(requests, 0);
    expect(app.activeTrip, isNull);
    expect(app.sharing, isFalse);
    app.dispose();
    await location.events.close();
  });

  test(
    'fresh crew login restores an active trip without silently enabling GPS',
    () async {
      final location = ControlledLocation()..permission = Completer<void>();
      final app = await controller(
        MockClient((request) async {
          if (request.url.path.endsWith('auth/crew/login')) {
            return http.Response(
              '{"access_token":"crew-token","role":"crew"}',
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'crew_id': 1,
              'crew_name': 'Testing Crew',
              'buses': [
                {
                  'id': 1,
                  'registration_number': 'SAMPLE-01',
                  'capacity': 45,
                  'active': true,
                },
              ],
              'routes': [route()],
              'active_trip': {
                'id': 10,
                'bus_id': 1,
                'route_id': 1,
                'bus_registration': 'SAMPLE-01',
                'route_name': 'Route',
                'destination': 'B',
                'status': 'active',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
        location: location,
      );
      await app.login('crew', '9999000001', 'test-password');
      expect(app.activeTrip?.id, 10);
      expect(app.crewId, 1);
      expect(app.sharing, isFalse);
      expect(location.events.hasListener, isFalse);
      app.dispose();
      await location.events.close();
    },
  );

  test(
    'acknowledging old queued GPS never makes the crew status live',
    () async {
      final oldCapture = DateTime.now().toUtc().subtract(
        const Duration(minutes: 2),
      );
      final prefs = await AppPreferences.load();
      await prefs.saveGps([
        {
          'server': server,
          'crew_id': 1,
          'trip_id': 10,
          'latitude': 10.1,
          'longitude': 76.3,
          'captured_at': oldCapture.toIso8601String(),
          'event_id': 'old-observation',
        },
      ]);
      final app = await controller(
        MockClient((_) async => http.Response('{"status":"ok"}', 200)),
      );
      app.role = 'crew';
      app.crewId = 1;
      app.api.token = 'token';
      app.activeTrip = activeTrip();
      app.sharing = true;
      app.lastCapture = DateTime.now().toUtc();
      await app.flushQueue();
      expect(app.lastUpload, isNotNull);
      expect(app.lastUploadedCapture, oldCapture);
      expect(app.hasFreshUploadedGps, isFalse);
      expect(app.pendingCount, 0);
      app.dispose();
    },
  );

  test(
    'expired staff sessions clear identity while retaining durable pending GPS',
    () async {
      final prefs = await AppPreferences.load();
      await prefs.saveGps([
        {
          'server': server,
          'crew_id': 1,
          'trip_id': 10,
          'latitude': 10.1,
          'longitude': 76.3,
          'captured_at': DateTime.now().toUtc().toIso8601String(),
          'event_id': 'not-uploaded',
        },
      ]);
      final app = await controller(
        MockClient(
          (_) async => http.Response('{"detail":"Token expired"}', 401),
        ),
      );
      app.role = 'crew';
      app.crewId = 1;
      app.api.token = 'expired';
      app.activeTrip = activeTrip();
      await expectLater(app.refreshCrew(), throwsA(isA<ApiException>()));
      expect(app.role, isNull);
      expect(app.api.token, isNull);
      expect(app.sessionMessage, contains('expired'));
      expect(prefs.pendingGps.single['event_id'], 'not-uploaded');
      app.dispose();
    },
  );

  test(
    'concurrent flush requests send each event once and preserve the second point',
    () async {
      final gate = Completer<void>();
      final sent = <String>[];
      final now = DateTime.now().toUtc();
      final prefs = await AppPreferences.load();
      await prefs.saveGps([
        for (var i = 1; i <= 2; i++)
          {
            'server': server,
            'crew_id': 1,
            'trip_id': 10,
            'latitude': 10.1,
            'longitude': 76.3,
            'speed_kmh': 0,
            'captured_at': now.add(Duration(milliseconds: i)).toIso8601String(),
            'event_id': '$i',
          },
      ]);
      final app = await controller(
        MockClient((request) async {
          sent.add(jsonDecode(request.body)['event_id'] as String);
          if (sent.length == 1) await gate.future;
          return http.Response('{"status":"ok"}', 200);
        }),
      );
      app.role = 'crew';
      app.crewId = 1;
      app.api.token = 'token';
      app.activeTrip = activeTrip();
      final first = app.flushQueue(), second = app.flushQueue();
      await Future<void>.delayed(Duration.zero);
      expect(sent, ['1']);
      gate.complete();
      await Future.wait([first, second]);
      expect(sent, ['1', '2']);
      expect(app.pendingCount, 0);
      expect(prefs.pendingGps, isEmpty);
      app.dispose();
    },
  );
}
