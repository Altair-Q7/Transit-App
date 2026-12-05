import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schooldemo/core/theme.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';
import 'package:schooldemo/features/trip_roles/role_screens.dart';
import 'package:schooldemo/features/trip_roles/route_map.dart';

Widget app(AppState state, UserRole role, {double textScale = 1}) {
  final screen = switch (role) {
    UserRole.driver => DriverHomeScreen(state: state),
    UserRole.attendant => AttendantHomeScreen(state: state),
    UserRole.parent => ParentHomeScreen(state: state),
    _ => const SizedBox(),
  };
  return MaterialApp(
    theme: buildTheme(false),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: screen,
  );
}

Future<void> openAssignedTrip(WidgetTester tester) async {
  await scrollTo(tester, find.text('View assigned trip'));
  await tester.tap(find.text('View assigned trip'));
  await tester.pumpAndSettle();
}

Future<void> navigate(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Open navigation'));
  await tester.pumpAndSettle();
  final scrollable = find
      .descendant(
        of: find.byKey(const ValueKey('workspace-navigation')),
        matching: find.byType(Scrollable),
      )
      .first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
  final destination = find.byKey(ValueKey('workspace-nav-$label'));
  await tester.scrollUntilVisible(destination, 180, scrollable: scrollable);
  await tester.tap(destination);
  await tester.pumpAndSettle();
}

Future<void> scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    220,
    scrollable: find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'staff confirm independently, start only when ready, and complete together',
    (tester) async {
      final state = AppState()..signIn(UserRole.driver);
      final trip = state.ownTrips.firstWhere(
        (t) => t.status == TripStatus.scheduled,
      );
      await tester.pumpWidget(app(state, UserRole.driver));
      await openAssignedTrip(tester);
      await scrollTo(
        tester,
        find.byKey(const ValueKey('confirm-own-presence')),
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('start-own-trip')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey('confirm-own-presence')));
      await tester.pumpAndSettle();
      expect(trip.driverConfirmed, isTrue);
      expect(trip.attendantConfirmed, isFalse);
      expect(trip.status, TripStatus.scheduled);
      expect(find.text('Confirm attendant'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      state.signIn(UserRole.attendant);
      await tester.pumpWidget(app(state, UserRole.attendant));
      await openAssignedTrip(tester);
      await scrollTo(
        tester,
        find.byKey(const ValueKey('confirm-own-presence')),
      );
      await tester.tap(find.byKey(const ValueKey('confirm-own-presence')));
      await tester.pumpAndSettle();
      expect(trip.status, TripStatus.ready);
      expect(find.byKey(const ValueKey('start-own-trip')), findsNothing);
      expect(find.byType(IllustratedRouteMap), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      state.signIn(UserRole.driver);
      await tester.pumpWidget(app(state, UserRole.driver));
      await openAssignedTrip(tester);
      await scrollTo(tester, find.byKey(const ValueKey('start-own-trip')));
      await tester.tap(find.byKey(const ValueKey('start-own-trip')));
      await tester.pumpAndSettle();
      expect(trip.status, TripStatus.active);
      await scrollTo(
        tester,
        find.byKey(const ValueKey('confirm-own-completion')),
      );
      await tester.tap(find.byKey(const ValueKey('confirm-own-completion')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Confirm my completion'),
      );
      await tester.pumpAndSettle();
      expect(trip.status, TripStatus.completionPending);
      expect(trip.attendantCompletion, isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      state.signIn(UserRole.attendant);
      await tester.pumpWidget(app(state, UserRole.attendant));
      await scrollTo(tester, find.text('Open active trip'));
      await tester.tap(find.text('Open active trip'));
      await tester.pumpAndSettle();
      await scrollTo(
        tester,
        find.byKey(const ValueKey('confirm-own-completion')),
      );
      await tester.tap(find.byKey(const ValueKey('confirm-own-completion')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Confirm my completion'),
      );
      await tester.pumpAndSettle();
      expect(trip.status, TripStatus.completed);
      expect(trip.tracking, isFalse);
      expect(
        state.notifications.any((n) => n.title == 'Trip completed'),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      state.dispose();
    },
  );

  testWidgets(
    'parent sees approved children and stale simulated tracking retains its sample',
    (tester) async {
      final state = AppState()..signIn(UserRole.parent, accountId: 'parent-2');
      final child = state.selectedChild;
      final trip = state.ownTrips.firstWhere((t) => t.tracking);
      await tester.pumpWidget(app(state, UserRole.parent));
      expect(find.text(child.name), findsOneWidget);
      for (final other in state.children.where(
        (c) => !state.approvedChildren.contains(c),
      )) {
        expect(find.text(other.name), findsNothing);
      }
      expect(find.text('Add Child'), findsNothing);
      expect(find.text('Report an Issue'), findsNothing);
      await navigate(tester, 'Trip Monitoring');
      final lastPosition = state.routeProgress(trip.id);
      final lastTime = state.locationUpdatedAt(trip.id);
      state.setConnected(false);
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Advance simulated location'));
      await tester.tap(find.text('Advance simulated location'));
      await tester.pumpAndSettle();
      expect(state.routeProgress(trip.id), lastPosition);
      expect(state.locationUpdatedAt(trip.id), lastTime);
      expect(state.bufferedLocations(trip.id), 1);
      state.setConnected(true);
      await tester.pumpAndSettle();
      expect(state.bufferedLocations(trip.id), 0);
      expect(state.routeProgress(trip.id), greaterThan(lastPosition));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      state.dispose();
    },
  );

  testWidgets(
    'manual fuel form and incident form remain usable with enlarged text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState()..signIn(UserRole.driver);
      await tester.pumpWidget(app(state, UserRole.driver, textScale: 2));
      await tester.pumpAndSettle();
      await navigate(tester, 'My Vehicle');
      await scrollTo(tester, find.byKey(const ValueKey('fuel-entry-bus-1')));
      await tester.tap(find.byKey(const ValueKey('fuel-entry-bus-1')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final vehicle = state.vehicle('bus-1');
      await tester.enterText(
        find.byType(TextFormField).at(0),
        '${vehicle.odometer + 2}',
      );
      await tester.enterText(find.byType(TextFormField).at(1), '20');
      await tester.enterText(find.byType(TextFormField).at(2), '1900');
      await scrollTo(tester, find.text('Save manual record'));
      await tester.tap(find.text('Save manual record'));
      await tester.pumpAndSettle();
      expect(
        state.maintenance.any(
          (m) =>
              m.vehicleId == vehicle.id && m.type == 'Fuel' && m.cost == 1900,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      // Let the successful-save snackbar finish before scrolling another page.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await navigate(tester, 'Incidents & Reports');
      await scrollTo(tester, find.text('Report a delay'));
      await tester.tap(find.text('Report a delay'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollTo(tester, find.text('What happened?'));
      await tester.enterText(
        find.byType(TextFormField).last,
        'Traffic congestion near the assigned stop.',
      );
      await scrollTo(tester, find.byType(CheckboxListTile));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Publish simulated trip update'));
      await tester.tap(find.text('Publish simulated trip update'));
      await tester.pumpAndSettle();
      expect(state.incidents.any((i) => i.type == 'Delayed'), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      state.dispose();
    },
  );

  testWidgets(
    'role home and navigation fit a narrow display with enlarged text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final layoutErrors = <String>[];
      for (final role in [
        UserRole.driver,
        UserRole.attendant,
        UserRole.parent,
      ]) {
        final state = AppState()..signIn(role);
        await tester.pumpWidget(app(state, role, textScale: 2));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${role.label} dashboard',
        );
        final pages = switch (role) {
          UserRole.driver => [
            'My Trips',
            'Trip Monitoring',
            'My Vehicle',
            'Announcements',
            'Incidents & Reports',
          ],
          UserRole.attendant => [
            'My Trips',
            'Safety & Care',
            'Announcements',
            'Incidents & Reports',
          ],
          _ => [
            'Trip History',
            'Trip Monitoring',
            'My Children',
            'Announcements',
          ],
        };
        for (final page in pages) {
          await navigate(tester, page);
          expect(
            tester
                .widget<Text>(
                  find.byKey(const ValueKey('workspace-page-title')),
                )
                .data,
            page,
          );
          final error = tester.takeException();
          if (error != null) layoutErrors.add('${role.label} $page: $error');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        state.dispose();
      }
      expect(layoutErrors, isEmpty);
    },
  );
}
