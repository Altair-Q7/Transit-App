import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schooldemo/app.dart';
import 'package:schooldemo/core/theme.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';
import 'package:schooldemo/features/school_admin/school_admin_screen.dart';

void main() {
  group('School administration rules', () {
    late AppState state;
    setUp(() => state = AppState()..signIn(UserRole.schoolAdmin));
    tearDown(() => state.dispose());

    test('fleet manager cannot exercise school approval authority', () {
      state.signIn(UserRole.fleetManager);
      expect(
        state.reviewStaff('driver-3', approve: true, reason: 'Test'),
        isNotNull,
      );
      expect(state.approveVehicle('bus-3'), isNotNull);
      expect(
        state.saveAnnouncement(title: 'Test', message: 'Notice'),
        isNotNull,
      );
      expect(
        state.inviteAdministrator('Another admin', 'second@school.demo'),
        isNotNull,
      );
    });

    test('expired staff records require submission and independent review', () {
      expect(
        state.reviewStaff('driver-3', approve: true, reason: 'Reviewed'),
        isNotNull,
      );
      expect(state.member('driver-3').eligible, isFalse);
      expect(
        state.submitStaffReview(
          'driver-3',
          identity: 'Fictional ID',
          licence: 'DEMO-LICENCE',
          expiry: DateTime(2028),
        ),
        isNull,
      );
      expect(state.member('driver-3').status, 'Submitted');
      expect(state.member('driver-3').eligible, isFalse);
      expect(
        state.reviewStaff('driver-3', approve: true, reason: ''),
        isNotNull,
      );
      expect(
        state.reviewStaff(
          'driver-3',
          approve: true,
          reason: 'Sample documents checked',
        ),
        isNull,
      );
      expect(state.member('driver-3').eligible, isTrue);
      expect(state.audit.last.actor, 'Dr. Meera Nair');
    });

    test(
      'guardian contact verification does not approve a student relationship',
      () {
        expect(
          state.inviteGuardian(
            name: 'New Guardian',
            email: 'new@school.demo',
            phone: '9000000099',
            childId: 'child-1',
          ),
          isNull,
        );
        final guardian = state.guardians.last;
        expect(
          state.updateGuardianLink(guardian.id, 'child-1', approved: true),
          isNotNull,
        );
        state.simulateGuardianAcceptance(guardian.id);
        expect(guardian.approvedChildIds, isEmpty);
        expect(
          state.updateGuardianLink(guardian.id, 'child-1', approved: true),
          isNull,
        );
        state.signIn(UserRole.parent, accountId: guardian.id);
        expect(state.profileName, 'New Guardian');
        expect(state.approvedChildren.map((c) => c.id), ['child-1']);
        state.signIn(UserRole.schoolAdmin);
        expect(
          state.updateGuardianLink(guardian.id, 'child-1', approved: false),
          isNull,
        );
        state.signIn(UserRole.parent, accountId: guardian.id);
        expect(state.approvedChildren, isEmpty);
        expect(state.role, isNull);
      },
    );

    test(
      'drafts and uploaded documents do not bypass operational approval',
      () {
        final draft = VehicleDraft(id: 'draft-test');
        expect(state.saveVehicleDraft(draft), isNull);
        expect(state.vehicle(draft.id).eligible, isFalse);
        expect(state.approveVehicle(draft.id), isNotNull);
        expect(
          state.reviewVehicleDocument(
            'doc-5',
            approve: true,
            reason: 'Expired test',
          ),
          isNotNull,
        );
        expect(
          state.submitVehicleDocument(
            'bus-3',
            'Insurance',
            'DEMO-RENEWAL',
            DateTime(2028),
          ),
          isNull,
        );
        final renewal = state.documents.firstWhere(
          (d) => d.vehicleId == 'bus-3' && d.name == 'Insurance',
        );
        expect(renewal.status, 'Uploaded');
        expect(state.approveVehicle('bus-3'), isNotNull);
        expect(
          state.reviewVehicleDocument(
            renewal.id,
            approve: true,
            reason: 'Sample checked',
          ),
          isNull,
        );
        expect(
          state.approveVehicle('bus-3'),
          isNotNull,
          reason: 'The assigned driver remains suspended.',
        );
      },
    );

    test(
      'pending completion intervention retains missing confirmation and reason',
      () {
        final trip = state.trip('TRP-1042');
        trip.status = TripStatus.completionPending;
        trip.driverCompletion = true;
        expect(state.resolvePendingCompletion(trip.id, ''), isNotNull);
        state.signIn(UserRole.fleetManager);
        expect(state.resolvePendingCompletion(trip.id, 'Test'), isNotNull);
        state.signIn(UserRole.schoolAdmin);
        expect(
          state.resolvePendingCompletion(
            trip.id,
            'Attendant phone unavailable; verified through school',
          ),
          isNull,
        );
        expect(trip.status, TripStatus.completed);
        expect(trip.attendantCompletion, isFalse);
        expect(trip.tracking, isFalse);
        expect(
          state.audit.last.detail,
          contains('Attendant phone unavailable'),
        );
      },
    );

    test(
      'invitations and final active administrator continuity are enforced',
      () {
        expect(state.setAdministratorActive('admin-1', false), isNotNull);
        expect(
          state.inviteAdministrator(
            'Second Administrator',
            'second@school.demo',
          ),
          isNull,
        );
        expect(state.schoolAdministrators.last.active, isFalse);
        expect(state.setAdministratorActive('admin-2', true), isNotNull);
        state.simulateAdministratorAcceptance('admin-2');
        expect(state.setAdministratorActive('admin-2', true), isNull);
        expect(state.setAdministratorActive('admin-1', false), isNull);
        expect(state.schoolAdministrators.last.primary, isTrue);
        expect(
          state.role,
          isNull,
          reason: 'Deactivating the current account signs it out.',
        );
      },
    );

    test('route changes retain the route used by completed trip history', () {
      final historical = state.trip('TRP-1036');
      final old = state.routeForTrip(historical);
      expect(
        state.saveSchoolRoute(old.id, 'Revised route', List.of(old.stops)),
        isNull,
      );
      expect(state.route(old.id).name, 'Revised route');
      expect(state.routeForTrip(historical).name, old.name);
    });
  });

  testWidgets('school administrator password login requires local OTP', (
    tester,
  ) async {
    final state = AppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(SarathyApp(state: state));
    await tester.tap(find.text('Let’s get started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('School Administrator'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(state.role, isNull);
    expect(find.text('Verify your account.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '246810');
    await tester.tap(find.text('Verify and continue'));
    await tester.pumpAndSettle();
    expect(state.role, UserRole.schoolAdmin);
    expect(_pageTitle(tester), 'Dashboard');
    expect(find.text('Good morning, Dr. Meera'), findsOneWidget);
    expect(find.byTooltip('Open navigation'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'all school website destinations and forms fit 360px at 200 percent text',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState()..signIn(UserRole.schoolAdmin);
      addTearDown(state.dispose);
      await tester.pumpWidget(_schoolApp(state, textScale: 2));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Dashboard initial viewport',
      );

      // Scrolling through the dashboard lays out every panel, including those
      // beyond the initial viewport, so oversized map/legend/cards are caught.
      await _scrollContentTo(tester, find.text('School announcements'));
      await _scrollContentTo(
        tester,
        find.text(state.visibleAnnouncements.take(2).last.title),
      );
      expect(
        tester.takeException(),
        isNull,
        reason: 'Complete enlarged dashboard',
      );

      for (final destination in schoolWorkspaceDestinations) {
        await _navigate(tester, destination.label);
        expect(_pageTitle(tester), destination.label);
        expect(
          find.byType(AppBar),
          findsOneWidget,
          reason: '${destination.label} must use the shared primary app bar',
        );
        expect(find.byType(NavigationBar), findsNothing);
        expect(tester.takeException(), isNull, reason: destination.label);
      }

      await _navigate(tester, 'Students & Parents');
      await _scrollContentTo(
        tester,
        find.widgetWithText(ChoiceChip, 'Students'),
      );
      expect(find.widgetWithText(ChoiceChip, 'Students'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Guardians'), findsOneWidget);
      expect(find.text('Invite staff'), findsNothing);
      await _scrollContentTo(tester, find.text('Register student'));
      expect(find.text('Register student'), findsOneWidget);
      await _contentTop(tester);
      await _scrollContentTo(
        tester,
        find.widgetWithText(ChoiceChip, 'Guardians'),
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Guardians'));
      await tester.pumpAndSettle();
      await _scrollContentTo(tester, find.text('Invite guardian'));
      expect(find.text('Register student'), findsNothing);
      expect(
        tester.takeException(),
        isNull,
        reason: 'Guardian relationship chooser',
      );

      await _navigate(tester, 'Staff Management');
      expect(find.widgetWithText(ChoiceChip, 'Students'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Guardians'), findsNothing);
      await _scrollContentTo(tester, find.text('Invite staff'));
      await tester.tap(find.text('Invite staff'));
      await tester.pumpAndSettle();
      expect(find.text('Invite transport staff'), findsOneWidget);
      expect(find.byType(AppBar), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Staff invitation form');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_pageTitle(tester), 'Staff Management');

      await _navigate(tester, 'Fleet & Vehicles');
      await _scrollContentTo(tester, find.text('Register vehicle'));
      await tester.tap(find.text('Register vehicle'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 of 5 · Vehicle details'), findsOneWidget);
      expect(find.byType(AppBar), findsOneWidget);
      expect(
        tester.takeException(),
        isNull,
        reason: 'Vehicle registration wizard',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_pageTitle(tester), 'Fleet & Vehicles');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_pageTitle(tester), 'Dashboard');
      expect(
        tester.takeException(),
        isNull,
        reason: 'Android back to Dashboard',
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'school workspace keeps the website navigation visible on tablets',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState()..signIn(UserRole.schoolAdmin);
      addTearDown(state.dispose);
      await tester.pumpWidget(_schoolApp(state));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsNothing);
      expect(find.byTooltip('Open navigation'), findsNothing);
      expect(
        find.byKey(const ValueKey('workspace-navigation')),
        findsOneWidget,
      );
      await _navigate(tester, 'Fleet & Vehicles', wide: true);
      expect(_pageTitle(tester), 'Fleet & Vehicles');
      expect(
        find.byKey(const ValueKey('workspace-navigation')),
        findsOneWidget,
      );
      expect(find.byType(AppBar), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

Widget _schoolApp(AppState state, {double textScale = 1}) => MaterialApp(
  theme: buildTheme(false),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: SchoolAdminScreen(state: state),
);

String? _pageTitle(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('workspace-page-title')))
    .data;

Finder _contentScrollable() => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .first;

Future<void> _contentTop(WidgetTester tester) async {
  tester.state<ScrollableState>(_contentScrollable()).position.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _scrollContentTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    240,
    scrollable: _contentScrollable(),
    maxScrolls: 100,
  );
  await tester.pumpAndSettle();
}

Future<void> _navigate(
  WidgetTester tester,
  String label, {
  bool wide = false,
}) async {
  if (!wide) {
    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
  }
  final menu = find.byKey(const ValueKey('workspace-navigation'));
  final scrollable = find
      .descendant(of: menu, matching: find.byType(Scrollable))
      .first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
  final target = find.byKey(ValueKey('workspace-nav-$label'));
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: scrollable,
    maxScrolls: 30,
  );
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}
