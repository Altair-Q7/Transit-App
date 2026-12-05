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
import 'package:sarathy_app/features/passenger/screens/journey_screen.dart';
import 'package:sarathy_app/features/passenger/widgets/stop_picker.dart';
import 'package:sarathy_app/shared/app_scope.dart';

Map<String, dynamic> _stop(int id) => {
  'id': id,
  'name': switch (id) {
    1 => 'Aluva Metro',
    2 => 'Edappally',
    _ => 'Kakkanad',
  },
  'route_id': 1,
  'route_name': 'Demo route',
  'sequence': id - 1,
  'latitude': 10.1 - id * .01,
  'longitude': 76.3,
  'is_sample': true,
};

http.Response _journey({int minutes = 5, int destination = 2}) => http.Response(
  jsonEncode([
    {
      'route': {
        'id': 1,
        'name': 'Demo route',
        'origin': 'Aluva',
        'destination': 'Kakkanad',
        'is_sample': true,
        'shape': [
          [76.3, 10.09],
          [76.3, 10.07],
        ],
        'stops': [_stop(1), _stop(2), _stop(3)],
      },
      'from_stop': _stop(1),
      'to_stop': _stop(destination),
      'stop_count': destination - 1,
      'arrivals': [
        {
          'trip_id': 10,
          'bus_registration': 'DEMO-01',
          'route_name': 'Demo route',
          'eta_minutes': minutes,
          'status': 'tracking',
          'captured_at': DateTime.now().toUtc().toIso8601String(),
        },
      ],
    },
  ]),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Widget _app(AppController controller, {bool active = true}) => AppScope(
  controller: controller,
  child: MaterialApp(
    home: Scaffold(body: JourneyScreen(isActive: active)),
  ),
);

Future<AppController> _controller(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) respond,
) async {
  SharedPreferences.setMockInitialValues({});
  final controller =
      AppController(
          api: ApiClient(
            baseUrl: 'https://demo.example/api/v1',
            client: MockClient(respond),
            readAttempts: 1,
          ),
          preferences: await AppPreferences.load(),
        )
        ..stops = [
          TransitStop.fromJson(_stop(1)),
          TransitStop.fromJson(_stop(2)),
          TransitStop.fromJson(_stop(3)),
        ];
  tester.view.physicalSize = const Size(700, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(_app(controller));
  return controller;
}

Future<void> _choose(WidgetTester tester, int picker, String name) async {
  await tester.ensureVisible(find.byType(StopPicker).at(picker));
  await tester.tap(find.byType(StopPicker).at(picker));
  // Fixed animation pumps also work while another request shows a spinner.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.widgetWithText(ListTile, name));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _search(WidgetTester tester) async {
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Find buses'));
  await tester.tap(find.widgetWithText(FilledButton, 'Find buses'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _selectJourney(WidgetTester tester) async {
  await _choose(tester, 0, 'Aluva Metro');
  await _choose(tester, 1, 'Edappally');
}

void main() {
  testWidgets(
    'submitted journeys refresh live arrivals without another search',
    (tester) async {
      var requests = 0;
      await _controller(tester, (request) async {
        expect(request.url.path, '/api/v1/public/journeys');
        requests++;
        return _journey(minutes: requests == 1 ? 5 : 2);
      });
      await tester.pump(const Duration(seconds: 6));
      expect(
        requests,
        0,
        reason: 'Opening the planner does not start a search.',
      );
      await _selectJourney(tester);
      await _search(tester);
      expect(find.text('About 5 min'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(requests, 2);
      expect(find.text('About 2 min'), findsOneWidget);
      expect(find.text('About 5 min'), findsNothing);
    },
  );

  testWidgets(
    'a hidden planner stops polling and refreshes when active again',
    (tester) async {
      var requests = 0;
      final controller = await _controller(tester, (_) async {
        requests++;
        return _journey();
      });
      await _selectJourney(tester);
      await _search(tester);
      expect(requests, 1);
      await tester.pumpWidget(_app(controller, active: false));
      await tester.pump(const Duration(seconds: 11));
      expect(requests, 1);
      await tester.pumpWidget(_app(controller));
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(requests, 2);
    },
  );

  testWidgets('changing a stop discards an older journey response', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    final destinations = <String?>[];
    await _controller(tester, (request) async {
      destinations.add(request.url.queryParameters['to_stop_id']);
      if (destinations.length == 1) return firstResponse.future;
      return _journey(minutes: 3, destination: 3);
    });
    await _selectJourney(tester);
    await _search(tester);
    await _choose(tester, 1, 'Kakkanad');
    firstResponse.complete(_journey());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('About 5 min'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    expect(destinations, ['2'], reason: 'A changed pair needs a new search.');
    await _search(tester);
    expect(destinations, ['2', '3']);
    expect(find.text('About 3 min'), findsOneWidget);
  });

  testWidgets('failed journey refresh hides the previous live arrival', (
    tester,
  ) async {
    var requests = 0;
    await _controller(tester, (_) async {
      requests++;
      return requests == 1
          ? _journey()
          : http.Response('{"detail":"Journey service unavailable"}', 503);
    });
    await _selectJourney(tester);
    await _search(tester);
    expect(find.text('About 5 min'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('Journey service unavailable'), findsOneWidget);
    expect(find.text('Arrivals unavailable'), findsOneWidget);
    expect(find.text('About 5 min'), findsNothing);
    expect(find.byTooltip('Track this bus'), findsNothing);
  });

  testWidgets('slow refreshes do not overlap or update a disposed planner', (
    tester,
  ) async {
    final delayedResponse = Completer<http.Response>();
    var requests = 0;
    await _controller(tester, (_) async {
      requests++;
      return requests == 1 ? _journey() : delayedResponse.future;
    });
    await _selectJourney(tester);
    await _search(tester);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 12));
    expect(requests, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    delayedResponse.complete(_journey(minutes: 1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
    expect(requests, 2);
  });
}
