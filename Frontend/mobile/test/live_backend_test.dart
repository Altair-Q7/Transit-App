import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:schooldemo/data/api_client.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';

/// Run explicitly against a disposable or permanent fictional demo server:
/// flutter test test/live_backend_test.dart \
///   --dart-define=SARATHY_INTEGRATION_URL=http://127.0.0.1:8001
/// This check signs in and reads data; its only command is permission-rejected.
void main() {
  const base = String.fromEnvironment('SARATHY_INTEGRATION_URL');
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'live Frappe sessions, scoped school models and OSM vector resources',
    () async {
      // This opt-in integration check deliberately uses the real network.
      // Widget tests keep Flutter's normal HTTP override.
      final previousHttpOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = previousHttpOverrides);
      FlutterSecureStorage.setMockInitialValues({});
      final roles = {
        'admin': UserRole.schoolAdmin,
        'fleet': UserRole.fleetManager,
        'ramesh': UserRole.driver,
        'anitha': UserRole.attendant,
        'james': UserRole.parent,
      };
      for (final entry in roles.entries) {
        final api = SarathyApi(base);
        final state = AppState(api: api);
        try {
          final login = await state.loginServer(
            '${entry.key}@stcarlos.demo',
            'Sarathy@123',
          );
          if (login['mfaRequired'] == true) {
            await state.verifyServer(login['challengeId'] as String, '246810');
          }
          expect(state.connected, isTrue, reason: entry.key);
          expect(state.role, entry.value);
          expect(state.persistentDemo, isTrue);
          expect(state.schoolId, 'SCH-DEMO-001');
          expect(state.routes, isNotEmpty);
          final stops = state.routes.expand((route) => route.stops).toList();
          expect(stops, isNotEmpty);
          expect(
            stops.any(
              (stop) => stop.latitude != null && stop.longitude != null,
            ),
            isTrue,
          );

          if (entry.value == UserRole.fleetManager) {
            final revision = state.revision;
            final count = state.children.length;
            expect(
              await state.remoteCommand('student.save', {
                'name': 'Permission probe - must not save',
              }),
              isNotNull,
            );
            expect(state.children.length, count);
            expect(state.revision, revision);

            for (final theme in ['light', 'dark']) {
              final style = await api.request(
                'GET',
                '/maps/style.json?theme=$theme',
              );
              expect(style['version'], 8);
              expect((style['layers'] as List).length, greaterThan(20));
              final sources = style['sources'] as Map;
              final source =
                  sources.values.firstWhere(
                        (value) => value is Map && value['type'] == 'vector',
                      )
                      as Map;
              final tileJson = source['url'] == null
                  ? source
                  : jsonDecode(
                          (await http.get(
                            Uri.parse(source['url'] as String),
                          )).body,
                        )
                        as Map;
              final stop = stops.firstWhere(
                (stop) => stop.latitude != null && stop.longitude != null,
              );
              const zoom = 12;
              const size = 1 << zoom;
              final x = ((stop.longitude! + 180) / 360 * size).floor();
              final latitude = stop.latitude! * math.pi / 180;
              final y =
                  ((1 -
                              math.log(
                                    math.tan(latitude) + 1 / math.cos(latitude),
                                  ) /
                                  math.pi) /
                          2 *
                          size)
                      .floor();
              final template = (tileJson['tiles'] as List).first as String;
              final tile = await http.get(
                Uri.parse(
                  template
                      .replaceAll('{z}', '$zoom')
                      .replaceAll('{x}', '$x')
                      .replaceAll('{y}', '$y'),
                ),
              );
              expect(tile.statusCode, 200, reason: '$theme OSM tile');
              expect(tile.bodyBytes.length, greaterThan(100));
            }
          }
          await state.disconnect();
          expect(state.role, isNull);
        } finally {
          state.dispose();
        }
      }
    },
    skip: base.isEmpty
        ? 'Set SARATHY_INTEGRATION_URL for live server QA.'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
