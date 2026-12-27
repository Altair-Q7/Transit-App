import 'dart:convert';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

/// This database belongs only to the fictional offline school. It never stores
/// server sessions or shares the connected Driver GPS outbox.
abstract interface class OfflineDemoStore {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> snapshot);
  Future<void> preserveUnreadableSnapshot();
  Future<void> close();
}

class SqliteOfflineDemoStore implements OfflineDemoStore {
  SqliteOfflineDemoStore({this.databaseProvider});

  final Future<Database> Function()? databaseProvider;
  Future<Database>? _opening;

  Future<Database> _database() => _opening ??= _open();

  Future<Database> _open() async {
    final db = databaseProvider != null
        ? await databaseProvider!()
        : await openDatabase(
            path.join(await getDatabasesPath(), 'sarathy_offline_demo_v1.db'),
            version: 1,
          );
    await db.execute(
      'CREATE TABLE IF NOT EXISTS demo_workspace '
      '(id INTEGER PRIMARY KEY CHECK(id=1), snapshot TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE IF NOT EXISTS demo_recovery '
      '(id INTEGER PRIMARY KEY AUTOINCREMENT, captured_at TEXT NOT NULL, '
      'snapshot TEXT NOT NULL)',
    );
    return db;
  }

  @override
  Future<Map<String, dynamic>?> read() async {
    final rows = await (await _database()).query('demo_workspace');
    if (rows.isEmpty) return null;
    final decoded = jsonDecode(rows.single['snapshot'] as String);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unsupported demo snapshot.');
    }
    return decoded;
  }

  @override
  Future<void> write(Map<String, dynamic> snapshot) async {
    await (await _database()).insert('demo_workspace', {
      'id': 1,
      'snapshot': jsonEncode(snapshot),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> preserveUnreadableSnapshot() async {
    final db = await _database();
    await db.transaction((txn) async {
      final rows = await txn.query('demo_workspace');
      if (rows.isNotEmpty) {
        await txn.insert('demo_recovery', {
          'captured_at': DateTime.now().toUtc().toIso8601String(),
          'snapshot': rows.single['snapshot'],
        });
      }
    });
  }

  @override
  Future<void> close() async {
    if (_opening != null) {
      final db = await _opening!;
      if (db.isOpen) await db.close();
      _opening = null;
    }
  }
}
