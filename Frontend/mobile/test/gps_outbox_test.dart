import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:schooldemo/data/api_client.dart';
import 'package:schooldemo/data/tracking_service.dart';

Future<void> until(bool Function() condition) async {
  for (var i = 0; i < 100; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('GPS outbox did not reach expected state.');
}

Position point({bool mocked = false}) => Position(
  longitude: 76.3371,
  latitude: 10.0123,
  timestamp: DateTime.now().toUtc(),
  accuracy: 8,
  altitude: 0,
  altitudeAccuracy: 1,
  heading: 45,
  headingAccuracy: 1,
  speed: 5,
  speedAccuracy: 1,
  isMocked: mocked,
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test(
    'offline GPS survives service restart and deletes only acknowledged sample IDs',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'sarathy-outbox-test-',
      );
      Future<Database> database() => databaseFactoryFfi.openDatabase(
        '${folder.path}/outbox.db',
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => db.execute(
            'CREATE TABLE points(id TEXT PRIMARY KEY, owner TEXT NOT NULL, trip TEXT NOT NULL, session TEXT NOT NULL, body TEXT NOT NULL, sequence INTEGER NOT NULL)',
          ),
        ),
      );
      var offline = true;
      final sent = <Map>[];
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          final e = jsonDecode(request.body) as Map;
          if ((e['path'] as String).endsWith('tracking-session')) {
            return http.Response(
              jsonEncode({
                'message': {
                  'trackingSessionId': 'session-1',
                  'updateSeconds': 10,
                  'source': 'gps',
                },
              }),
              200,
            );
          }
          final body = e['body'] as Map;
          if (offline) throw const SocketException('no network');
          final samples = (body['samples'] as List).cast<Map>();
          sent.addAll(samples);
          return http.Response(
            jsonEncode({
              'message': {
                'accepted': samples.map((s) => s['sampleId']).toList(),
                'duplicates': [],
                'rejected': [],
              },
            }),
            200,
          );
        }),
      );
      final stream = StreamController<Position>();
      final service = DriverTrackingService(
        api,
        ownerId: 'driver-1',
        onChange: () {},
        databaseProvider: database,
        positionStreamFactory: (_) => stream.stream,
      );
      await service.start('trip-1');
      stream.add(point());
      await until(
        () => service.bufferedCount == 1 && service.lastError != null,
      );
      final db = await database();
      final stored = await db.query('points');
      expect(stored, hasLength(1));
      final sample = jsonDecode(stored.first['body'] as String) as Map;
      expect(sample['sequence'], 1);
      expect(sample['sequence'], inInclusiveRange(0, 2147483647));
      expect(sample['source'], 'gps');
      expect(sample['capturedAt'], endsWith('Z'));
      expect(sample['sampleId'], matches(RegExp(r'^[0-9a-f-]{36}$')));
      await service.stop(clear: false);
      service.dispose();
      await stream.close();
      await db.close();
      offline = false;
      final restarted = DriverTrackingService(
        api,
        ownerId: 'driver-1',
        onChange: () {},
        databaseProvider: database,
        positionStreamFactory: (_) => const Stream<Position>.empty(),
      );
      await restarted.start('trip-1');
      await until(() => sent.isNotEmpty && restarted.bufferedCount == 0);
      expect(sent.single['sampleId'], sample['sampleId']);
      await restarted.stop(clear: false);
      restarted.dispose();
      final reopened = await database();
      expect(await reopened.query('points'), isEmpty);
      await reopened.close();
      api.dispose();
      await folder.delete(recursive: true);
    },
  );

  test(
    'server sequence and durable acknowledged counter survive an empty-queue restart',
    () async {
      final db = await _legacyDatabase();
      final accepted = <Map>[];
      var serverNext = 20;
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          final e = jsonDecode(request.body) as Map;
          if ((e['path'] as String).endsWith('tracking-session')) {
            return _reply({
              'trackingSessionId': 'same-session',
              'nextSequence': serverNext,
            });
          }
          final samples = ((e['body'] as Map)['samples'] as List).cast<Map>();
          accepted.addAll(samples);
          return _reply({
            'accepted': samples.map((s) => s['sampleId']).toList(),
          });
        }),
      );
      for (var run = 0; run < 2; run++) {
        final stream = StreamController<Position>();
        final service = DriverTrackingService(
          api,
          ownerId: 'driver-1',
          onChange: () {},
          databaseProvider: () async => db,
          positionStreamFactory: (_) => stream.stream,
        );
        await service.start('trip-1');
        await service.flush();
        stream.add(point());
        await until(
          () => accepted.length == run + 1 && service.bufferedCount == 0,
        );
        expect(accepted.last['sequence'], 20 + run);
        expect(accepted.last['sequence'], inInclusiveRange(0, 2147483647));
        await service.stop(clear: false);
        service.dispose();
        await stream.close();
        // The local counter must remain safe even against an older server
        // which does not yet remember acknowledged sequence numbers.
        serverNext = 1;
      }
      await db.close();
      api.dispose();
    },
  );

  for (final refusal in [401, 403]) {
    test(
      'old-session $refusal and legacy oversized rows remain held while current GPS syncs',
      () async {
        final db = await _legacyDatabase();
        final originals = <String, String>{};
        for (final row in [
          ('old-point', 'old-session', 1),
          ('legacy-point', 'current-session', 1796275000000),
        ]) {
          final body = jsonEncode({'sampleId': row.$1, 'sequence': row.$3});
          originals[row.$1] = body;
          await db.insert('points', {
            'id': row.$1,
            'owner': 'driver-1',
            'trip': 'trip-1',
            'session': row.$2,
            'body': body,
            'sequence': row.$3,
          });
        }
        final accepted = <Map>[];
        final api = SarathyApi(
          'https://school.example',
          client: MockClient((request) async {
            final e = jsonDecode(request.body) as Map;
            if ((e['path'] as String).endsWith('tracking-session')) {
              return _reply({
                'trackingSessionId': 'current-session',
                'nextSequence': 8,
              });
            }
            final body = e['body'] as Map;
            if (body['trackingSessionId'] == 'old-session') {
              return _reply({
                'detail': 'This earlier login has been revoked.',
              }, refusal);
            }
            final samples = (body['samples'] as List).cast<Map>();
            accepted.addAll(samples);
            return _reply({
              'accepted': samples.map((s) => s['sampleId']).toList(),
            });
          }),
        );
        final stream = StreamController<Position>();
        final service = DriverTrackingService(
          api,
          ownerId: 'driver-1',
          onChange: () {},
          databaseProvider: () async => db,
          positionStreamFactory: (_) => stream.stream,
        );
        await service.start('trip-1');
        await until(
          () => service.quarantinedCount == 2 && service.lastError != null,
        );
        stream.add(point());
        await until(() => accepted.isNotEmpty && service.bufferedCount == 2);
        expect(accepted.single['sequence'], 8);
        final held = await db.query('points');
        expect(held, hasLength(2));
        for (final row in held) {
          expect(row['body'], originals[row['id']]);
          expect(row['quarantine_reason'], isNotEmpty);
        }
        expect(service.lastError, contains('retained'));
        expect(service.lastError, contains('$refusal'));
        await service.stop(clear: false);
        service.dispose();
        await stream.close();
        await db.close();
        api.dispose();
      },
    );
  }

  test(
    'mock positions are visibly rejected without entering the durable GPS queue',
    () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => db.execute(
            'CREATE TABLE points(id TEXT PRIMARY KEY, owner TEXT NOT NULL, trip TEXT NOT NULL, session TEXT NOT NULL, body TEXT NOT NULL, sequence INTEGER NOT NULL)',
          ),
        ),
      );
      final api = SarathyApi(
        'https://school.example',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'message': {
                'trackingSessionId': 's',
                'updateSeconds': 10,
                'source': 'gps',
              },
            }),
            200,
          ),
        ),
      );
      final stream = StreamController<Position>();
      final service = DriverTrackingService(
        api,
        ownerId: 'driver-1',
        onChange: () {},
        databaseProvider: () async => db,
        positionStreamFactory: (_) => stream.stream,
      );
      await service.start('trip-1');
      stream.add(point(mocked: true));
      await until(() => service.lastError != null);
      expect(service.lastError, contains('mock'));
      expect(await db.query('points'), isEmpty);
      await service.stop(clear: false);
      service.dispose();
      await stream.close();
      await db.close();
      api.dispose();
    },
  );
}

Future<Database> _legacyDatabase() => databaseFactoryFfi.openDatabase(
  inMemoryDatabasePath,
  options: OpenDatabaseOptions(
    version: 1,
    onCreate: (db, _) => db.execute(
      'CREATE TABLE points(id TEXT PRIMARY KEY, owner TEXT NOT NULL, trip TEXT NOT NULL, session TEXT NOT NULL, body TEXT NOT NULL, sequence INTEGER NOT NULL)',
    ),
  ),
);

http.Response _reply(Object value, [int status = 200]) =>
    http.Response(jsonEncode({'message': value}), status);
