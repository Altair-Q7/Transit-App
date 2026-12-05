import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// Tokens are kept in Android encrypted storage, never in preferences or logs.
class SarathyApi {
  SarathyApi(
    String baseUrl, {
    http.Client? client,
    FlutterSecureStorage? storage,
    this.frappe = true,
  }) : baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
       _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage();
  final String baseUrl;
  final bool frappe;
  final http.Client _client;
  final FlutterSecureStorage _storage;
  String? accessToken, refreshToken;
  Future<void>? _refreshing;
  Map<String, String> get headers => {
    'Content-Type': 'application/json',
    if (accessToken != null) 'Authorization': 'Bearer $accessToken',
  };
  Future<String?> readPreference(String key) =>
      _storage.read(key: 'sarathy.preference.$key');
  Future<void> writePreference(String key, String value) =>
      _storage.write(key: 'sarathy.preference.$key', value: value);
  Future<bool> restore() async {
    accessToken = await _storage.read(key: 'sarathy.access');
    refreshToken = await _storage.read(key: 'sarathy.refresh');
    return refreshToken != null;
  }

  Future<void> saveSession(Map<String, dynamic> value) async {
    accessToken = value['accessToken'] as String;
    refreshToken = value['refreshToken'] as String;
    await _storage.write(key: 'sarathy.access', value: accessToken);
    await _storage.write(key: 'sarathy.refresh', value: refreshToken);
  }

  Future<void> clearSession() async {
    accessToken = null;
    refreshToken = null;
    await _storage.delete(key: 'sarathy.access');
    await _storage.delete(key: 'sarathy.refresh');
  }

  Future<Map<String, dynamic>> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
    bool retry = true,
  ]) async {
    try {
      final uri = Uri.parse(
        frappe
            ? (baseUrl.contains('/api/method/')
                  ? baseUrl
                  : '$baseUrl/api/method/sarathy.api.dispatch')
            : '$baseUrl$path',
      );
      final requestHeaders = Map<String, String>.from(headers);
      if (path.startsWith('/auth/') &&
          !['/auth/logout', '/auth/password'].contains(path)) {
        requestHeaders.remove('Authorization');
      }
      final response =
          await (frappe
                  ? _client.post(
                      uri,
                      headers: requestHeaders,
                      body: jsonEncode({
                        'path': path,
                        'method': method,
                        'body': body ?? {},
                      }),
                    )
                  : method == 'GET'
                  ? _client.get(uri, headers: requestHeaders)
                  : _client.post(
                      uri,
                      headers: requestHeaders,
                      body: jsonEncode(body ?? {}),
                    ))
              .timeout(const Duration(seconds: 30));
      dynamic value;
      try {
        value = jsonDecode(response.body);
      } catch (_) {
        value = {};
      }
      if (frappe && value is Map && value['message'] is Map) {
        value = value['message'];
      }
      if (response.statusCode == 401 &&
          retry &&
          refreshToken != null &&
          !(path.startsWith('/auth/') &&
              !['/auth/logout', '/auth/password'].contains(path))) {
        await (_refreshing ??= _refresh().whenComplete(
          () => _refreshing = null,
        ));
        return request(method, path, body, false);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = value is Map ? value['detail'] : null;
        throw ApiFailure(
          detail is String
              ? detail
              : 'Request failed (${response.statusCode}).',
          response.statusCode,
        );
      }
      return value is Map
          ? Map<String, dynamic>.from(value)
          : <String, dynamic>{};
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure(
        'The server took too long. Your change has not been confirmed. Retry when connected.',
      );
    } on Exception {
      throw const ApiFailure(
        'Cannot reach Sarathy. Check your connection and retry. Changes have not been saved.',
      );
    }
  }

  Future<void> _refresh() async {
    try {
      await saveSession(
        await request('POST', '/auth/refresh', {
          'refreshToken': refreshToken,
        }, false),
      );
    } catch (_) {
      await clearSession();
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      if (refreshToken != null) {
        await request('POST', '/auth/logout', {
          'refreshToken': refreshToken,
        }, false);
      }
    } finally {
      await clearSession();
    }
  }

  Uri serviceUri(String method, [Map<String, String>? query]) {
    final root = Uri.parse(baseUrl);
    return root.replace(
      path: '/api/method/sarathy.api.$method',
      queryParameters: query,
    );
  }

  Future<Uint8List> downloadDocument(String id) async {
    final response = await _client
        .get(
          serviceUri('download_document', {'document_id': id}),
          headers: headers,
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode == 401 && refreshToken != null) {
      await _refresh();
      return downloadDocument(id);
    }
    if (response.statusCode != 200) {
      throw ApiFailure(
        'Document could not be downloaded (${response.statusCode}).',
        response.statusCode,
      );
    }
    return response.bodyBytes;
  }

  Future<Map<String, dynamic>> uploadDocument(
    String id,
    String filename,
    Uint8List bytes,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      serviceUri('upload_document'),
    );
    if (accessToken != null) {
      request.headers['Authorization'] = 'Bearer $accessToken';
    }
    request.fields['document_id'] = id;
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    final response = await http.Response.fromStream(
      await _client.send(request).timeout(const Duration(seconds: 45)),
    );
    dynamic result;
    try {
      result = jsonDecode(response.body);
    } catch (_) {
      result = {};
    }
    if (result is Map && result['message'] is Map) result = result['message'];
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiFailure(
        result is Map
            ? result['detail']?.toString() ?? 'Document upload failed.'
            : 'Document upload failed.',
        response.statusCode,
      );
    }
    return Map<String, dynamic>.from(result as Map);
  }

  void dispose() => _client.close();
}
