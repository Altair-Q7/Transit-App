import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:schooldemo/data/api_client.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';

Map<String, dynamic> workspace() =>
    jsonDecode(File('test/fixtures/server_workspace.json').readAsStringSync())
        as Map<String, dynamic>;
Map<String, dynamic> envelope(http.Request request) =>
    jsonDecode(request.body) as Map<String, dynamic>;
http.Response response(Object value, [int status = 200]) => http.Response(
  jsonEncode({'message': value}),
  status,
  headers: {'content-type': 'application/json'},
);
Map<String, dynamic> session() => {
  'accessToken': 'access-test',
  'refreshToken': 'refresh-test',
  'expiresIn': 900,
  'user': workspace()['currentUser'],
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'Frappe dispatch carries logical method, path, payload and bearer',
    () async {
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/method/sarathy.api.dispatch');
          expect(request.headers['Authorization'], 'Bearer access-test');
          expect(envelope(request), {
            'path': '/maps/search?q=Kochi',
            'method': 'GET',
            'body': {},
          });
          return response({'results': []});
        }),
      );
      api.accessToken = 'access-test';
      expect(await api.request('GET', '/maps/search?q=Kochi'), {'results': []});
      api.dispose();
    },
  );

  test(
    'MFA must finish before a scoped server workspace becomes accessible',
    () async {
      var verification = false;
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          final e = envelope(request);
          if (e['path'] == '/auth/login') {
            return response({
              'mfaRequired': true,
              'challengeId': 'challenge',
              'demoCode': '246810',
            });
          }
          if (e['path'] == '/auth/verify') {
            expect(e['body'], {'challengeId': 'challenge', 'code': '246810'});
            verification = true;
            return response(session());
          }
          expect(verification, isTrue);
          expect(e['path'], '/workspace');
          return response(workspace());
        }),
      );
      final state = AppState(api: api);
      expect(
        (await state.loginServer(
          'admin@stcarlos.demo',
          'Sarathy@123',
        ))['mfaRequired'],
        true,
      );
      expect(state.role, isNull);
      await state.verifyServer('challenge', '246810');
      expect(state.role, UserRole.schoolAdmin);
      expect(state.persistentDemo, isTrue);
      expect(state.routes.first.stops.first.latitude, isNotNull);
      expect(state.trips.every((t) => t.status != TripStatus.active), isTrue);
      state.dispose();
    },
  );

  test(
    'connected changes await acknowledgement and reject without local save fallback',
    () async {
      final completion = Completer<http.Response>();
      Map<String, dynamic>? sent;
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          sent = envelope(request);
          return completion.future;
        }),
      );
      final state = AppState(api: api)..applyWorkspace(workspace());
      final before = state.children.length;
      final operation = state.saveStudent(
        name: 'Unconfirmed child',
        className: '4A',
        admission: 'TEST-1',
        routeId: state.routes.first.id,
        stop: state.routes.first.stops.first.name,
      );
      expect(operation, isA<Future<String?>>());
      expect(state.serverBusy, isTrue);
      expect(state.children.length, before);
      await Future<void>.delayed(Duration.zero);
      expect(sent!['path'], '/commands');
      final body = sent!['body'] as Map;
      expect(body['name'], 'student.save');
      expect(body['idempotencyKey'], isNotEmpty);
      completion.complete(
        response({
          'detail': 'Only a school administrator may save this record.',
        }, 403),
      );
      expect(await operation, contains('school administrator'));
      expect(state.children.length, before);
      expect(state.serverBusy, isFalse);
      state.dispose();
    },
  );

  test(
    'successful server commands replace the snapshot with the server revision',
    () async {
      final next = workspace();
      next['revision'] = (next['revision'] as int) + 1;
      next['school']['name'] = 'Updated by server';
      final api = SarathyApi(
        'https://school.example',
        client: MockClient(
          (request) async => response({
            'workspace': next,
            'result': {},
            'revision': next['revision'],
          }),
        ),
      );
      final state = AppState(api: api)..applyWorkspace(workspace());
      expect(await state.setSchoolProfileName('Updated by server'), isNull);
      expect(state.schoolName, 'Updated by server');
      expect(state.revision, next['revision']);
      state.dispose();
    },
  );

  test(
    '401 refresh rotates tokens once and retries the authenticated request',
    () async {
      var reads = 0, refreshes = 0;
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          final e = envelope(request);
          if (e['path'] == '/auth/refresh') {
            refreshes++;
            return response({
              ...session(),
              'accessToken': 'new-access',
              'refreshToken': 'new-refresh',
            });
          }
          reads++;
          if (reads == 1) return response({'detail': 'Expired'}, 401);
          expect(request.headers['Authorization'], 'Bearer new-access');
          return response({'ok': true});
        }),
      );
      await api.saveSession(session());
      expect(await api.request('GET', '/workspace'), {'ok': true});
      expect(refreshes, 1);
      expect(api.refreshToken, 'new-refresh');
      api.dispose();
    },
  );

  test(
    'network loss reports failure and retains the last server snapshot',
    () async {
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((_) async => throw const SocketException('offline')),
      );
      final state = AppState(api: api)..applyWorkspace(workspace());
      final original = state.schoolName;
      expect(
        await state.setSchoolProfileName('Must not be saved'),
        contains('Cannot reach'),
      );
      expect(state.schoolName, original);
      state.dispose();
    },
  );

  test(
    'platform administrator cannot bypass the mobile school role boundary',
    () async {
      final value = session();
      value['user'] = {...(value['user'] as Map), 'role': 'superAdmin'};
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((_) async => response(value)),
      );
      final state = AppState(api: api);
      await expectLater(
        state.loginServer('platform@sarathy.demo', 'Sarathy@123'),
        throwsA(isA<ApiFailure>()),
      );
      expect(state.role, isNull);
      expect(api.accessToken, isNull);
      state.dispose();
    },
  );
  test(
    'public auth omits a stale token before Frappe authentication runs',
    () async {
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          expect(request.headers.containsKey('Authorization'), isFalse);
          return response({'mfaRequired': true});
        }),
      );
      api.accessToken = 'expired-access';
      await api.request('POST', '/auth/login', {
        'contact': 'admin@stcarlos.demo',
        'password': 'example',
      });
      api.dispose();
    },
  );

  test(
    'retrying an unconfirmed command preserves its idempotency key',
    () async {
      final keys = <String>[];
      var first = true;
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          final command = envelope(request)['body'] as Map;
          keys.add(command['idempotencyKey'] as String);
          if (first) {
            first = false;
            throw const SocketException('connection dropped after send');
          }
          return response({'workspace': workspace(), 'result': {}});
        }),
      );
      final state = AppState(api: api)..applyWorkspace(workspace());
      expect(await state.setSchoolProfileName('Retry me'), isNotNull);
      expect(await state.setSchoolProfileName('Retry me'), isNull);
      expect(keys, hasLength(2));
      expect(keys[0], keys[1]);
      state.dispose();
    },
  );
}
