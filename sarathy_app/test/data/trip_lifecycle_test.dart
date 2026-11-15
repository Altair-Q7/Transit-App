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
import 'package:sarathy_app/data/preferences.dart';

class TestLocation extends LocationService {
  TestLocation({this.denied = false});
  final bool denied;
  final events = StreamController<Position>.broadcast();
  @override
  Future<void> ensurePermission() async {
    if (denied) throw const LocationException('Location denied');
  }

  @override
  Future<Position> current() async => Position(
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
  @override
  Stream<Position> stream() => events.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<AppController> create(
    TestLocation location,
    List<String> requests,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiClient(
      client: MockClient((request) async {
        requests.add(request.url.path);
        if (request.url.path.endsWith('start') ||
            request.url.path.contains('end/')) {
          return http.Response(
            jsonEncode({
              'id': 10,
              'bus_id': 1,
              'route_id': 1,
              'bus_registration': 'BUS',
              'route_name': 'Route',
              'destination': 'B',
              'status': request.url.path.endsWith('start')
                  ? 'active'
                  : 'completed',
              'started_at': DateTime.now()
                  .toUtc()
                  .subtract(const Duration(minutes: 1))
                  .toIso8601String(),
            }),
            200,
          );
        }
        return http.Response(
          request.url.path.endsWith('ping') ? '{"status":"ok"}' : '[]',
          200,
        );
      }),
    )..token = 'token';
    return AppController(
        api: api,
        location: location,
        preferences: await AppPreferences.load(),
      )
      ..role = 'crew'
      ..crewId = 1;
  }

  test(
    'completion stops the location stream and clears active trip queue',
    () async {
      final location = TestLocation();
      final requests = <String>[];
      final app = await create(location, requests);
      await app.startTrip(1, 1);
      expect(app.sharing, isTrue);
      expect(location.events.hasListener, isTrue);
      await app.endTrip();
      expect(app.sharing, isFalse);
      expect(app.activeTrip, isNull);
      expect(location.events.hasListener, isFalse);
      expect(app.pendingCount, 0);
      expect(requests.any((path) => path.contains('end/10')), isTrue);
      app.dispose();
      await location.events.close();
    },
  );
  test(
    'signing out cancels location sharing and removes staff credentials',
    () async {
      final location = TestLocation();
      final app = await create(location, []);
      await app.startTrip(1, 1);
      await app.logout();
      expect(app.sharing, isFalse);
      expect(location.events.hasListener, isFalse);
      expect(app.api.token, isNull);
      expect(app.role, isNull);
      app.dispose();
      await location.events.close();
    },
  );
  test(
    'a temporary GPS stream error can recover without restarting the trip',
    () async {
      final location = TestLocation();
      final app = await create(location, []);
      await app.startTrip(1, 1);
      location.events.addError(
        const LocationException('Temporary fix unavailable'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(app.sharing, isTrue);
      expect(location.events.hasListener, isTrue);
      await app.stopSharing();
      app.dispose();
      await location.events.close();
    },
  );
  test('denied location cannot accidentally start an active trip', () async {
    final location = TestLocation(denied: true);
    final requests = <String>[];
    final app = await create(location, requests);
    await expectLater(app.startTrip(1, 1), throwsA(isA<LocationException>()));
    expect(requests, isEmpty);
    expect(app.activeTrip, isNull);
    app.dispose();
    await location.events.close();
  });
}
