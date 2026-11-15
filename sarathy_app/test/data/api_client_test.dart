import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sarathy_app/data/api_client.dart';

void main() {
  test('crew login sends JSON while operator login uses a form', () async {
    final requests = <http.Request>[];
    final api = ApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('{"access_token":"test-token"}', 200);
      }),
    );
    await api.post('auth/crew/login', {
      'phone': '12345',
      'password': 'password',
    });
    await api.post('auth/operator/login', {
      'username': 'op@example.com',
      'password': 'password',
    }, form: true);
    expect(jsonDecode(requests[0].body)['phone'], '12345');
    expect(requests[1].bodyFields['username'], 'op@example.com');
    api.close();
  });
  test(
    'protected calls carry token and failed API messages remain actionable',
    () async {
      final api = ApiClient(
        baseUrl: 'http://localhost/api/v1',
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer token');
          return http.Response('{"detail":"Trip is no longer active"}', 409);
        }),
      )..token = 'token';
      await expectLater(
        api.post('trips/ping', {}),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('no longer active'),
          ),
        ),
      );
      api.close();
    },
  );
  test(
    'malformed upstream response becomes a readable service error',
    () async {
      final api = ApiClient(
        client: MockClient(
          (_) async => http.Response('<html>bad gateway</html>', 502),
        ),
      );
      await expectLater(
        api.get('public/stops'),
        throwsA(
          isA<ApiException>().having((e) => e.retryable, 'retryable', isTrue),
        ),
      );
      api.close();
    },
  );
}
