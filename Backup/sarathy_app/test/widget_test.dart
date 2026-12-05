import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarathy_app/app.dart';
import 'package:sarathy_app/data/api_client.dart';
import 'package:sarathy_app/data/app_controller.dart';
import 'package:sarathy_app/data/models.dart';
import 'package:sarathy_app/data/preferences.dart';

void main() {
  Future<AppController> createController() async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppController(
      preferences: await AppPreferences.load(),
      api: ApiClient(
        client: MockClient(
          (request) async =>
              http.Response('{"detail":"Incorrect phone or password"}', 401),
        ),
      ),
    );
    controller.stops = [
      TransitStop.fromJson({
        'id': 1,
        'name': 'Aluva Metro',
        'route_id': 1,
        'route_name': 'Aluva → Edappally',
        'sequence': 0,
        'latitude': 10.1,
        'longitude': 76.3,
      }),
    ];
    return controller;
  }

  testWidgets(
    'guest entry works and search filters actual stop data',
    (tester) async {
      final controller = await createController();
      await tester.pumpWidget(SarathyApp(controller: controller));
      expect(find.text('Your next bus,\nclearly.'), findsOneWidget);
      expect(controller.role, isNull);
      await tester.tap(find.text('Search stops or destinations'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'impossible-query');
      await tester.pump();
      expect(find.text('No matching stops'), findsOneWidget);
      expect(find.text('Aluva Metro'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
    variant: TargetPlatformVariant({TargetPlatform.linux}),
  );
  testWidgets(
    'invalid crew credentials stay on sign in and show backend error',
    (tester) async {
      final controller = await createController();
      await tester.pumpWidget(SarathyApp(controller: controller));
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Crew sign in'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '9999000001');
      await tester.enterText(find.byType(TextFormField).last, 'incorrect');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Incorrect phone or password'), findsOneWidget);
      expect(controller.role, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
    variant: TargetPlatformVariant({TargetPlatform.linux}),
  );
  testWidgets(
    'passenger home supports narrow screens and large text',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final controller = await createController();
      await tester.pumpWidget(SarathyApp(controller: controller));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final tab in ['Plan trip', 'Saved', 'More']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$tab supports large text',
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
    variant: TargetPlatformVariant({TargetPlatform.linux}),
  );
}
