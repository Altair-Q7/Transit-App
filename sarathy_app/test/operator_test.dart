import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarathy_app/data/api_client.dart';
import 'package:sarathy_app/data/app_controller.dart';
import 'package:sarathy_app/data/models.dart';
import 'package:sarathy_app/data/preferences.dart';
import 'package:sarathy_app/features/operator/widgets/operator_forms.dart';
import 'package:sarathy_app/shared/app_scope.dart';
import 'package:sarathy_app/shared/theme/app_theme.dart';

const _roadShape = [
  [76.3, 10.1],
  [76.35, 10.16],
  [76.4, 10.2],
];

TransitRoute _route() => TransitRoute.fromJson({
  'id': 7,
  'name': 'Aluva to Edappally',
  'origin': 'Aluva',
  'destination': 'Edappally',
  'shape': _roadShape,
  'stops': [
    {
      'id': 1,
      'route_id': 7,
      'name': 'Aluva',
      'sequence': 0,
      'latitude': 10.1,
      'longitude': 76.3,
    },
    {
      'id': 2,
      'route_id': 7,
      'name': 'Edappally',
      'sequence': 5,
      'latitude': 10.2,
      'longitude': 76.4,
    },
  ],
});

http.Response _readResponse(http.Request request) {
  if (request.url.path.endsWith('/incidents')) {
    return http.Response('[]', 200);
  }
  if (request.url.path.endsWith('/stats')) {
    return http.Response('{}', 200);
  }
  return http.Response(
    '{"buses":[],"routes":[],"crew":[],"active_trips":[]}',
    200,
  );
}

Future<AppController> _controller(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  return AppController(
    api: ApiClient(
      client: client,
      baseUrl: 'https://test.example/api/v1',
      retryDelay: Duration.zero,
    )..token = 'operator-token',
    preferences: await AppPreferences.load(),
  )..role = 'operator';
}

Future<void> _openForm(
  WidgetTester tester,
  AppController controller,
  Widget form,
) async {
  await tester.pumpWidget(
    AppScope(
      controller: controller,
      child: MaterialApp(
        theme: SarathyTheme.build(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => form)),
              child: const Text('Open form'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open form'));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'bus validation prevents invalid requests and a server failure retains edits',
    (tester) async {
      final writes = <http.Request>[];
      var reject = true;
      final app = await _controller(
        MockClient((request) async {
          if (request.method == 'GET') return _readResponse(request);
          writes.add(request);
          return reject
              ? http.Response('{"detail":"Registration already exists"}', 409)
              : http.Response('{}', 200);
        }),
      );
      await _openForm(tester, app, const BusFormScreen());
      await tester.enterText(find.byType(TextFormField).at(1), '201');
      await _save(tester, 'Add bus');
      expect(find.text('This field is required'), findsOneWidget);
      expect(find.text('Enter a number from 1 to 200'), findsOneWidget);
      expect(writes, isEmpty);

      await tester.enterText(
        find.byType(TextFormField).first,
        '  KL 07 AB 1234  ',
      );
      await tester.enterText(find.byType(TextFormField).at(1), '40');
      await _save(tester, 'Add bus');
      expect(writes, hasLength(1));
      expect(writes.single.method, 'POST');
      expect(writes.single.url.path, '/api/v1/buses');
      expect(writes.single.headers['Authorization'], 'Bearer operator-token');
      expect(jsonDecode(writes.single.body), {
        'registration_number': 'KL 07 AB 1234',
        'capacity': 40,
      });
      expect(find.text('Registration already exists'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        '  KL 07 AB 1234  ',
      );
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(1))
            .controller!
            .text,
        '40',
      );

      reject = false;
      await _save(tester, 'Add bus');
      expect(writes, hasLength(2));
      expect(find.text('Open form'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      app.dispose();
    },
  );

  for (final moveStop in [false, true]) {
    testWidgets(
      moveStop
          ? 'moving a route stop clears outdated road geometry'
          : 'renaming a route preserves its imported road geometry',
      (tester) async {
        final writes = <http.Request>[];
        final app = await _controller(
          MockClient((request) async {
            if (request.method == 'GET') return _readResponse(request);
            writes.add(request);
            return http.Response('{}', 200);
          }),
        );
        await _openForm(tester, app, RouteFormScreen(route: _route()));
        await tester.enterText(
          find.byType(TextFormField).first,
          'Renamed route',
        );
        if (moveStop) {
          await tester.ensureVisible(find.byType(TextFormField).at(4));
          await tester.enterText(find.byType(TextFormField).at(4), '10.125');
        }
        await _save(tester, 'Save route');
        expect(writes, hasLength(1));
        expect(writes.single.method, 'PUT');
        expect(writes.single.url.path, '/api/v1/routes/7');
        final body = jsonDecode(writes.single.body) as Map<String, dynamic>;
        expect(body['name'], 'Renamed route');
        expect(body['shape'], moveStop ? isEmpty : _roadShape);
        expect(body['stops'][0]['latitude'], moveStop ? 10.125 : 10.1);
        expect(body['stops'][1]['sequence'], 1);
        expect(find.text('Open form'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        app.dispose();
      },
    );
  }

  testWidgets('route validation includes fields scrolled out of view', (
    tester,
  ) async {
    final writes = <http.Request>[];
    final app = await _controller(
      MockClient((request) async {
        writes.add(request);
        return http.Response('{}', 200);
      }),
    );
    await _openForm(tester, app, RouteFormScreen(route: _route()));
    await tester.ensureVisible(find.byType(TextFormField).at(4));
    await tester.enterText(find.byType(TextFormField).at(4), 'NaN');
    await _save(tester, 'Save route');
    expect(writes, isEmpty);
    expect(find.text('Enter a value from -90.0 to 90.0'), findsOneWidget);
    expect(find.byType(RouteFormScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
  });

  testWidgets('logout during a save keeps the expired-session screen open', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    var writes = 0;
    final app = await _controller(
      MockClient((request) {
        writes++;
        return response.future;
      }),
    );
    await _openForm(tester, app, const BusFormScreen());
    await tester.enterText(find.byType(TextFormField).first, 'KL 07 AB 1234');
    await tester.tap(find.widgetWithText(FilledButton, 'Add bus'));
    await tester.pump();
    expect(writes, 1);
    await app.logout();
    await tester.pump();
    expect(find.text('Sign in again'), findsOneWidget);
    response.complete(http.Response('{}', 200));
    await tester.pumpAndSettle();
    expect(find.text('Sign in again'), findsOneWidget);
    expect(find.text('Open form'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
  });
}
