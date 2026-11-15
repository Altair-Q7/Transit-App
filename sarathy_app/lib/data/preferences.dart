import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Only local preferences, public reference data and pending GPS are stored.
/// Staff passwords and session tokens are never persisted here.
class AppPreferences {
  AppPreferences(this.store);
  final SharedPreferences store;
  static Future<AppPreferences> load() async =>
      AppPreferences(await SharedPreferences.getInstance());

  Set<int> get savedStops => (store.getStringList('saved_stops') ?? [])
      .map(int.tryParse)
      .whereType<int>()
      .toSet();
  Future<void> saveStops(Set<int> ids) async {
    await store.setStringList('saved_stops', ids.map((id) => '$id').toList());
  }

  Set<int> savedStopsFor(String server) =>
      (store.getStringList(_key('saved_stops', server)) ?? [])
          .map(int.tryParse)
          .whereType<int>()
          .toSet();
  Future<void> saveStopsFor(String server, Set<int> ids) async {
    await store.setStringList(
      _key('saved_stops', server),
      ids.map((id) => '$id').toList(),
    );
  }

  String get theme => store.getString('theme') ?? 'system';
  Future<void> saveTheme(String mode) async {
    await store.setString('theme', mode);
  }

  List<Map<String, dynamic>> get pendingGps {
    try {
      final raw = jsonDecode(store.getString('pending_gps') ?? '[]');
      if (raw is! List) return [];
      return raw
          .whereType<Map>()
          .map((p) => Map<String, dynamic>.from(p))
          .where(
            (p) =>
                p['server'] is String &&
                p['crew_id'] is int &&
                p['trip_id'] is int &&
                p['event_id'] is String &&
                DateTime.tryParse(p['captured_at'] as String? ?? '') != null,
          )
          .toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> saveGps(List<Map<String, dynamic>> queue) async {
    await store.setString('pending_gps', jsonEncode(queue));
  }

  PublicCache? publicCacheFor(String server) {
    try {
      final value = store.getString(_key('public_cache', server));
      if (value == null) return null;
      final raw = jsonDecode(value);
      if (raw is! Map) return null;
      final fetchedAt = DateTime.tryParse(raw['fetched_at'] as String? ?? '');
      final data = raw['data'];
      if (fetchedAt == null || data is! Map) return null;
      return PublicCache(fetchedAt.toUtc(), Map<String, dynamic>.from(data));
    } on FormatException {
      return null;
    }
  }

  Future<void> savePublicCache(
    String server,
    Map<String, dynamic> data,
    DateTime fetchedAt,
  ) async {
    await store.setString(
      _key('public_cache', server),
      jsonEncode({
        'fetched_at': fetchedAt.toUtc().toIso8601String(),
        'data': data,
      }),
    );
  }

  String _key(String name, String server) =>
      '$name:${Uri.encodeComponent(server)}';
}

class PublicCache {
  const PublicCache(this.fetchedAt, this.data);
  final DateTime fetchedAt;
  final Map<String, dynamic> data;
}
