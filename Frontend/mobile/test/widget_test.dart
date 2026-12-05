import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schooldemo/app.dart';
import 'package:schooldemo/core/theme.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';
import 'package:schooldemo/features/manager/manager_screens.dart';

void main() {
  testWidgets('manager password login requires OTP before operational access', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(SarathyApp(state: state));
    await tester.tap(find.text('Let’s get started'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(state.role, isNull);
    expect(find.text('Verify your account.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '246810');
    await tester.tap(find.text('Verify and continue'));
    await tester.pumpAndSettle();
    expect(state.role, UserRole.fleetManager);
    expect(find.text('Good morning, Arun'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
  testWidgets(
    'manager workspace exposes website sections without school approval controls',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState()..signIn(UserRole.fleetManager);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(false),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: FleetManagerHomeScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Fleet & Vehicles',
        'Routes & Stops',
        'Trip Scheduling',
        'Trip Monitoring',
        'Maintenance',
        'Announcements',
        'Incidents & Reports',
        'Documents & Compliance',
        'Staff Directory',
      ]) {
        await tester.tap(find.byTooltip('Open navigation'));
        await tester.pumpAndSettle();
        final destination = find.byKey(ValueKey('workspace-nav-$label'));
        await tester.scrollUntilVisible(
          destination,
          180,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('workspace-navigation')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await Scrollable.ensureVisible(
          tester.element(destination),
          alignment: .5,
        );
        await tester.pumpAndSettle();
        await tester.tap(destination);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('workspace-page-title')))
              .data,
          label,
        );
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.text('Register vehicle'), findsNothing);
        expect(find.text('Invite staff'), findsNothing);
        expect(tester.takeException(), isNull, reason: label);
      }
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
  testWidgets(
    'manager home and forms support 360px display at twice text size',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState()..signIn(UserRole.fleetManager);
      for (final screen in <Widget>[
        FleetManagerHomeScreen(state: state),
        TripFormScreen(state: state),
        MaintenanceFormScreen(state: state),
        ManagerIncidentForm(state: state),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(false),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: screen,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: screen.runtimeType.toString(),
        );
        await tester.pumpWidget(const SizedBox());
      }
      state.dispose();
    },
  );
}
