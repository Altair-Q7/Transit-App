import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarathy_app/data/api_client.dart';
import 'package:sarathy_app/data/app_controller.dart';
import 'package:sarathy_app/data/models.dart';
import 'package:sarathy_app/data/preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('saved stops and theme survive a controller restart', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await AppPreferences.load();
    final first = AppController(api: ApiClient(), preferences: preferences);
    await first.toggleSaved(42);
    await first.setTheme('dark');
    final second = AppController(api: ApiClient(), preferences: preferences);
    expect(second.savedStops, {42});
    expect(second.themeName, 'dark');
    first.dispose();
    second.dispose();
  });
  test('old GPS positions remain stale regardless of a refreshed response', () {
    final position = LivePosition.fromJson({
      'latitude': 10,
      'longitude': 76,
      'speed_kmh': 30,
      'captured_at': DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: 29))
          .toIso8601String(),
    });
    expect(position.isStale, isTrue);
  });
  test(
    'offline queue retains capture time, retries same event, then removes acknowledged point',
    () async {
      final captured = DateTime.now().toUtc().toIso8601String();
      SharedPreferences.setMockInitialValues({
        'pending_gps': jsonEncode([
          {
            'server': 'http://localhost:8000/api/v1',
            'crew_id': 1,
            'trip_id': 10,
            'latitude': 10.1,
            'longitude': 76.2,
            'speed_kmh': 30,
            'captured_at': captured,
            'event_id': 'offline-1',
          },
        ]),
      });
      var offline = true;
      final api = ApiClient(
        baseUrl: 'http://localhost:8000/api/v1',
        client: MockClient((request) async {
          if (request.url.path.endsWith('ping')) {
            final body = jsonDecode(request.body);
            expect(body['captured_at'], captured);
            expect(body['event_id'], 'offline-1');
            expect(body.containsKey('crew_id'), isFalse);
            if (offline) throw http.ClientException('offline');
            return http.Response('{"status":"duplicate"}', 200);
          }
          throw StateError('Unexpected request');
        }),
      )..token = 'token';
      final controller =
          AppController(api: api, preferences: await AppPreferences.load())
            ..role = 'crew'
            ..crewId = 1
            ..activeTrip = TransitTrip.fromJson({
              'id': 10,
              'bus_id': 1,
              'route_id': 1,
              'bus_registration': 'BUS',
              'route_name': 'Route',
              'destination': 'B',
              'status': 'active',
            });
      await controller.flushQueue();
      expect(controller.pendingCount, 1);
      offline = false;
      await controller.flushQueue();
      expect(controller.pendingCount, 0);
      expect(controller.preferences.pendingGps, isEmpty);
      controller.dispose();
    },
  );
}
