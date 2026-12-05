import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config.dart';

class ApiException implements Exception {
  const ApiException(this.message, [this.statusCode]);
  final String message;
  final int? statusCode;
  bool get retryable =>
      statusCode == null || statusCode == 429 || statusCode! >= 500;
  bool get unauthorized => statusCode == 401;
  @override
  String toString() => message;
}

/// The only HTTP boundary. Safe reads can retry a sleeping test service once;
/// mutations never retry automatically because the server may have committed.
class ApiClient {
  ApiClient({
    http.Client? client,
    String? baseUrl,
    this.requestTimeout = const Duration(seconds: 45),
    this.readAttempts = 2,
    this.retryDelay = const Duration(milliseconds: 400),
  }) : _client = client ?? http.Client(),
       baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceFirst(
         RegExp(r'/$'),
         '',
       );

  final http.Client _client;
  final String baseUrl;
  final Duration requestTimeout, retryDelay;
  final int readAttempts;
  String? token;
  bool _closed = false;

  Future<dynamic> get(String path, [Map<String, String>? query]) =>
      _request('GET', path, query: query);
  Future<dynamic> post(
    String path,
    Map<String, dynamic> body, {
    bool form = false,
  }) => _request('POST', path, body: body, form: form);
  Future<dynamic> patch(String path, Map<String, dynamic> body) =>
      _request('PATCH', path, body: body);
  Future<dynamic> put(String path, Map<String, dynamic> body) =>
      _request('PUT', path, body: body);

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool form = false,
  }) async {
    final uri = Uri.parse('$baseUrl/$path').replace(queryParameters: query);
    // Snapshot identity at invocation, so a late retry cannot use a new login.
    final isPublic =
        path.startsWith('public/') ||
        path.startsWith('eta/') ||
        path.startsWith('geo/') ||
        path.startsWith('auth/');
    final requestToken = isPublic ? null : token;
    final attempts = method == 'GET' ? readAttempts.clamp(1, 2) : 1;
    for (var attempt = 0; attempt < attempts; attempt++) {
      if (_closed) throw const ApiException('This connection has closed.');
      try {
        final request = http.Request(method, uri)
          ..headers['Accept'] = 'application/json';
        if (requestToken != null) {
          request.headers['Authorization'] = 'Bearer $requestToken';
        }
        if (body != null) {
          if (form) {
            request.bodyFields = body.map((k, v) => MapEntry(k, v.toString()));
          } else {
            request.headers['Content-Type'] = 'application/json';
            request.body = jsonEncode(body);
          }
        }
        final response = await (() async => http.Response.fromStream(
          await _client.send(request),
        ))().timeout(requestTimeout);
        dynamic decoded;
        try {
          decoded = response.body.isEmpty ? null : jsonDecode(response.body);
        } on FormatException {
          throw ApiException(
            'The service returned an unreadable response. Please retry.',
            response.statusCode,
          );
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          final detail = decoded is Map ? decoded['detail'] : null;
          throw ApiException(
            detail is String
                ? detail
                : response.statusCode == 401
                ? 'Your session has expired. Sign in again.'
                : response.statusCode == 429
                ? 'Too many requests. Please wait a moment and retry.'
                : 'Check the information and try again.',
            response.statusCode,
          );
        }
        return decoded;
      } on TimeoutException {
        if (attempt + 1 >= attempts) {
          throw const ApiException(
            'The test service may be waking up. Please try again in a moment.',
          );
        }
      } on http.ClientException {
        if (attempt + 1 >= attempts) {
          throw const ApiException(
            'Unable to connect. Check your connection and try again.',
          );
        }
      } on ApiException catch (error) {
        final transient =
            error.statusCode == 502 ||
            error.statusCode == 503 ||
            error.statusCode == 504;
        // A missing optional map provider is a deliberate 503, not a cold start.
        if (!transient || path.startsWith('geo/') || attempt + 1 >= attempts) {
          rethrow;
        }
      }
      await Future<void>.delayed(retryDelay);
    }
    throw const ApiException('Unable to connect. Please retry.');
  }

  void close() {
    _closed = true;
    _client.close();
  }
}
