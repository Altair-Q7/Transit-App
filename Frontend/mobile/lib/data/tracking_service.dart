import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'api_client.dart';

String pointUuid() {
  final r = Random.secure();
  final v = List.generate(16, (_) => r.nextInt(256));
  v[6] = (v[6] & 15) | 64;
  v[8] = (v[8] & 63) | 128;
  final h = v.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Driver-only GPS. Samples are committed to SQLite before sending and removed
/// only after individual acknowledgement, rejection, or a terminal session ACK.
class DriverTrackingService {
  DriverTrackingService(
    this.api, {
    required this.onChange,
    required this.ownerId,
    this.databaseProvider,
    this.positionStreamFactory,
  });
  final SarathyApi api;
  final VoidCallback onChange;
  final String ownerId;
  final Future<Database> Function()? databaseProvider;
  final Stream<Position> Function(LocationSettings)? positionStreamFactory;
  Database? _db;
  Future<Database>? _opening;
  StreamSubscription<Position>? _positions;
  Timer? _flushTimer;
  bool _sending = false;
  String? tripId, sessionId, lastError;
  String? _quarantineReason, _locationError;
  int bufferedCount = 0, quarantinedCount = 0, _sequence = 0;
  static const _maxSequence = 2147483647;
  DateTime? lastCapturedAt, lastSyncedAt, _lastCollected;
  int updateSeconds = 10;
  bool get collecting => _positions != null;

  Future<String?> requestDriverPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return 'Enable location on this phone before starting the trip.';
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      return 'Location access is blocked. Enable it for Sarathy in Android Settings.';
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      return 'Location permission is required for the driver to share this trip.';
    }
    return null;
  }

  Future<Database> _database() => _opening ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final db = _db = databaseProvider != null
        ? await databaseProvider!()
        : await openDatabase(
            path.join(await getDatabasesPath(), 'sarathy_location_outbox.db'),
            version: 2,
            onCreate: (db, _) => db.execute(
              'CREATE TABLE points(id TEXT PRIMARY KEY, owner TEXT NOT NULL, trip TEXT NOT NULL, session TEXT NOT NULL, body TEXT NOT NULL, sequence INTEGER NOT NULL, quarantine_reason TEXT)',
            ),
            onUpgrade: (db, old, _) async {
              if (old < 2) {
                await db.execute(
                  'ALTER TABLE points ADD COLUMN quarantine_reason TEXT',
                );
              }
            },
          );
    // The injected database used by durable-outbox tests may have a v1 schema.
    final columns = await db.rawQuery('PRAGMA table_info(points)');
    if (!columns.any((column) => column['name'] == 'quarantine_reason')) {
      await db.execute('ALTER TABLE points ADD COLUMN quarantine_reason TEXT');
    }
    await db.execute(
      'CREATE TABLE IF NOT EXISTS session_sequences(owner TEXT NOT NULL, trip TEXT NOT NULL, session TEXT NOT NULL, last_sequence INTEGER NOT NULL, PRIMARY KEY(owner,trip,session))',
    );
    return db;
  }

  Future<void> start(String id) async {
    if (collecting && tripId == id) return;
    await stop(clear: false);
    const storage = FlutterSecureStorage();
    var device = await storage.read(key: 'sarathy.deviceId');
    device ??= pointUuid();
    await storage.write(key: 'sarathy.deviceId', value: device);
    final result = await api.request('POST', '/trips/$id/tracking-session', {
      'deviceId': device,
      'source': 'gps',
    });
    tripId = id;
    sessionId = result['trackingSessionId'] as String;
    updateSeconds = (result['updateSeconds'] as num?)?.toInt() ?? 10;
    final db = await _database();
    await db.update(
      'points',
      {
        'quarantine_reason':
            'Legacy GPS sequence is outside the server integer range; original sample retained for review.',
      },
      where:
          'owner=? AND trip=? AND (sequence<0 OR sequence>?) AND quarantine_reason IS NULL',
      whereArgs: [ownerId, id, _maxSequence],
    );
    final rows = await db.rawQuery(
      'SELECT MAX(sequence) AS sequence FROM points WHERE owner=? AND trip=? AND session=? AND quarantine_reason IS NULL',
      [ownerId, id, sessionId],
    );
    final counters = await db.query(
      'session_sequences',
      where: 'owner=? AND trip=? AND session=?',
      whereArgs: [ownerId, id, sessionId],
    );
    final serverNext = (result['nextSequence'] as num?)?.toInt() ?? 1;
    _sequence = max(
      max(0, serverNext - 1),
      max(
        (rows.first['sequence'] as num?)?.toInt() ?? 0,
        counters.isEmpty ? 0 : (counters.first['last_sequence'] as num).toInt(),
      ),
    );
    lastError = null;
    _locationError = null;
    final settings = defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            forceLocationManager: true,
            accuracy: LocationAccuracy.best,
            distanceFilter: 0,
            intervalDuration: Duration(seconds: updateSeconds),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Sarathy trip GPS is active',
              notificationText:
                  'Sharing this assigned trip. Location stops when the trip ends or you sign out.',
              enableWakeLock: true,
              setOngoing: true,
            ),
          )
        : LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 0);
    _positions =
        (positionStreamFactory?.call(settings) ??
                Geolocator.getPositionStream(locationSettings: settings))
            .listen(
              (p) async {
                final now = DateTime.now();
                if (_lastCollected != null &&
                    now.difference(_lastCollected!).inSeconds < updateSeconds) {
                  return;
                }
                if (!p.latitude.isFinite ||
                    !p.longitude.isFinite ||
                    !p.accuracy.isFinite ||
                    p.accuracy < 0 ||
                    p.isMocked) {
                  lastError = _locationError =
                      'An invalid or mock location was ignored.';
                  onChange();
                  return;
                }
                final activeSession = sessionId;
                if (tripId != id || activeSession == null) return;
                if (_sequence >= _maxSequence) {
                  lastError = _locationError =
                      'GPS sequence capacity reached. Re-enable trip GPS with a new tracking session.';
                  onChange();
                  return;
                }
                _lastCollected = now;
                _locationError = null;
                final sample = {
                  'sampleId': pointUuid(),
                  'sequence': ++_sequence,
                  'capturedAt': p.timestamp.toUtc().toIso8601String(),
                  'latitude': p.latitude,
                  'longitude': p.longitude,
                  'accuracy': p.accuracy,
                  'source': 'gps',
                  if (p.speed.isFinite && p.speed >= 0) 'speed': p.speed,
                  if (p.heading.isFinite && p.heading >= 0)
                    'heading': p.heading,
                };
                await db.transaction((txn) async {
                  await txn.insert('points', {
                    'id': sample['sampleId'],
                    'owner': ownerId,
                    'trip': id,
                    'session': activeSession,
                    'body': jsonEncode(sample),
                    'sequence': sample['sequence'],
                  }, conflictAlgorithm: ConflictAlgorithm.ignore);
                  await txn.insert(
                    'session_sequences',
                    {
                      'owner': ownerId,
                      'trip': id,
                      'session': activeSession,
                      'last_sequence': sample['sequence'],
                    },
                    conflictAlgorithm: ConflictAlgorithm.replace,
                  );
                });
                lastCapturedAt = p.timestamp;
                await _count();
                onChange();
                unawaited(flush());
              },
              onError: (Object e) {
                lastError = _locationError = 'GPS unavailable: $e';
                onChange();
              },
            );
    _flushTimer = Timer.periodic(
      Duration(seconds: updateSeconds),
      (_) => unawaited(flush()),
    );
    await _count();
    unawaited(flush());
    onChange();
  }

  Future<void> _count() async {
    final db = await _database();
    bufferedCount =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM points WHERE owner=?', [
            ownerId,
          ]),
        ) ??
        0;
    quarantinedCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM points WHERE owner=? AND quarantine_reason IS NOT NULL',
            [ownerId],
          ),
        ) ??
        0;
    final held = await db.query(
      'points',
      columns: ['quarantine_reason'],
      where: 'owner=? AND quarantine_reason IS NOT NULL',
      whereArgs: [ownerId],
      limit: 1,
    );
    _quarantineReason = held.firstOrNull?['quarantine_reason'] as String?;
  }

  Future<void> flush() async {
    if (_sending || tripId == null) return;
    _sending = true;
    final sendingTrip = tripId!, activeSession = sessionId;
    String? failure;
    try {
      final db = await _database();
      // Send each original session independently: never rewrite sample identity.
      // Prioritise the current session so a revoked old login cannot block it.
      final rows = await db.rawQuery(
        'SELECT * FROM points WHERE owner=? AND trip=? AND quarantine_reason IS NULL ORDER BY CASE WHEN session=? THEN 0 ELSE 1 END,sequence LIMIT 50',
        [ownerId, sendingTrip, activeSession],
      );
      if (rows.isEmpty) return;
      for (final session
          in rows.map((row) => row['session'] as String).toSet()) {
        final batch = rows.where((r) => r['session'] == session).toList();
        Map<String, dynamic> response;
        try {
          response = await api
              .request('POST', '/trips/$sendingTrip/locations', {
                'trackingSessionId': session,
                'samples': batch
                    .map((r) => jsonDecode(r['body'] as String))
                    .toList(),
              });
        } on ApiFailure catch (error) {
          if (session != activeSession &&
              [401, 403, 422].contains(error.status)) {
            await db.update(
              'points',
              {
                'quarantine_reason':
                    'Earlier tracking session refused (${error.status}): ${error.message}. Original sample retained for review.',
              },
              where:
                  'owner=? AND trip=? AND session=? AND quarantine_reason IS NULL',
              whereArgs: [ownerId, sendingTrip, session],
            );
            continue;
          }
          rethrow;
        }
        final acknowledged = <String>[
          ...((response['accepted'] as List?) ?? []).cast<String>(),
          ...((response['duplicates'] as List?) ?? []).cast<String>(),
        ];
        final rejected = (response['rejected'] as List?) ?? [];
        for (final r in rejected) {
          if (r is Map && r['sampleId'] is String) {
            acknowledged.add(r['sampleId'] as String);
          }
        }
        await db.transaction((txn) async {
          for (final id in acknowledged) {
            await txn.delete(
              'points',
              where: 'id=? AND owner=? AND trip=? AND session=?',
              whereArgs: [id, ownerId, sendingTrip, session],
            );
          }
        });
        if (rejected.isNotEmpty) {
          failure =
              '${rejected.length} GPS points were rejected: ${(rejected.first as Map)['reason']}';
        } else {
          lastSyncedAt = DateTime.now();
        }
      }
    } catch (e) {
      failure = 'GPS saved on this device; waiting to sync. $e';
      if (e is ApiFailure && e.status == 409) {
        // Verify terminal trip state separately before discarding queued points.
        try {
          final status = await api.request(
            'GET',
            '/trips/$sendingTrip/tracking',
          );
          if (['completed', 'cancelled'].contains(status['status'])) {
            await stop(clear: true);
          }
        } catch (_) {
          /* keep the durable outbox until the server can confirm */
        }
      }
    } finally {
      _sending = false;
      await _count();
      lastError = [
        ?failure,
        ?_locationError,
        if (quarantinedCount > 0)
          '$quarantinedCount GPS samples retained on this device for review. $_quarantineReason Current-session GPS can continue syncing.',
      ].join(' ');
      if (lastError!.isEmpty) lastError = null;
      onChange();
    }
  }

  Future<void> stop({required bool clear}) async {
    _flushTimer?.cancel();
    _flushTimer = null;
    await _positions?.cancel();
    _positions = null;
    if (clear && tripId != null) {
      final db = await _database();
      await db.delete(
        'points',
        where: 'owner=? AND trip=?',
        whereArgs: [ownerId, tripId],
      );
    }
    tripId = null;
    sessionId = null;
    _lastCollected = null;
    if (_db != null) await _count();
    onChange();
  }

  void dispose() {
    _flushTimer?.cancel();
    unawaited(_positions?.cancel());
    _positions = null;
    // Keep the database handle alive until any in-flight durable write finishes.
  }
}
