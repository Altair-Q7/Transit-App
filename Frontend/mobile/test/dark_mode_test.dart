import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:schooldemo/app.dart';
import 'package:schooldemo/data/api_client.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';
import 'package:schooldemo/features/manager/manager_screens.dart';
import 'package:schooldemo/features/school_admin/school_admin_screen.dart';
import 'package:schooldemo/features/trip_roles/role_screens.dart';
import 'package:schooldemo/features/trip_roles/route_map.dart';
import 'package:schooldemo/shared/ui.dart';

const _rolePages = <UserRole, List<String>>{
  UserRole.schoolAdmin: [
    'Dashboard',
    'Students & Parents',
    'Staff Management',
    'Fleet & Vehicles',
    'Routes & Stops',
    'Trip Scheduling',
    'Trip Monitoring',
    'Maintenance',
    'Announcements',
    'Incidents & Reports',
    'School Settings',
  ],
  UserRole.fleetManager: [
    'Dashboard',
    'Fleet & Vehicles',
    'Routes & Stops',
    'Trip Scheduling',
    'Trip Monitoring',
    'Maintenance',
    'Announcements',
    'Incidents & Reports',
    'Documents & Compliance',
    'Staff Directory',
  ],
  UserRole.driver: [
    'Dashboard',
    'My Trips',
    'Trip Monitoring',
    'My Vehicle',
    'Announcements',
    'Incidents & Reports',
  ],
  UserRole.attendant: [
    'Dashboard',
    'My Trips',
    'Safety & Care',
    'Announcements',
    'Incidents & Reports',
  ],
  UserRole.parent: [
    'Dashboard',
    'Trip History',
    'Trip Monitoring',
    'My Children',
    'Announcements',
  ],
};

void main() {
  testWidgets(
    'connected sign-in and MFA labels remain readable after live theme changes',
    (tester) async {
      _narrowDisplay(tester);
      FlutterSecureStorage.setMockInitialValues({});
      final api = SarathyApi(
        'https://school.example',
        client: MockClient((request) async {
          final envelope = jsonDecode(request.body) as Map;
          expect(envelope['path'], '/auth/login');
          return http.Response(
            jsonEncode({
              'message': {
                'mfaRequired': true,
                'challengeId': 'theme-check',
                'demoCode': '246810',
              },
            }),
            200,
          );
        }),
      );
      final state = AppState(api: api);
      addTearDown(state.dispose);
      await tester.pumpWidget(SarathyApp(state: state));
      await tester.pumpAndSettle();

      Future<void> checkButton(String label) async {
        await _scrollTo(tester, find.text(label));
        _expectReadableText(tester, find.text(label), label);
      }

      await checkButton('Sign in');
      for (final target in ['dark', 'light', 'dark']) {
        await tester.tap(find.byTooltip('Switch to $target mode'));
        await tester.pumpAndSettle();
        await checkButton('Sign in');
      }
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('One more step.'), findsOneWidget);
      await checkButton('Verify and continue');
      await tester.tap(find.byTooltip('Switch to light mode'));
      await tester.pumpAndSettle();
      await checkButton('Verify and continue');
      await tester.tap(find.byTooltip('Switch to dark mode'));
      await tester.pumpAndSettle();
      await checkButton('Verify and continue');
      _expectReadableText(
        tester,
        find.text('Verification code'),
        'Connected MFA input label',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'Welcome badges preserve contrast in ${dark ? "dark" : "light"} mode',
      (tester) async {
        final state = AppState()..setDarkMode(dark);
        addTearDown(state.dispose);
        await tester.pumpWidget(SarathyApp(state: state));
        await tester.pumpAndSettle();
        _expectReadableText(
          tester,
          find.text('SCHOOL TRANSPORT, TOGETHER'),
          'Fixed gold welcome badge',
        );
        _expectReadableText(
          tester,
          find.text('FICTIONAL DEMO'),
          'Dark media badge',
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  for (final dark in [false, true]) {
    test(
      '${dark ? 'Dark' : 'Light'} semantic text meets normal-text contrast',
      () {
        final theme = buildTheme(dark);
        final palette = theme.extension<AppPalette>()!;
        for (final surface in [
          palette.background,
          palette.surface,
          palette.surfaceRaised,
          palette.surfaceMuted,
        ]) {
          for (final foreground in [palette.text, palette.muted]) {
            expect(
              _contrast(foreground, surface),
              greaterThanOrEqualTo(4.5),
              reason:
                  'Body and metadata text must remain readable on every page surface.',
            );
          }
        }
        for (final pair in [
          (palette.success, palette.successSurface),
          (palette.warning, palette.warningSurface),
          (palette.danger, palette.dangerSurface),
          (palette.info, palette.infoSurface),
          (palette.onAccent, palette.accent),
        ]) {
          expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
        }
        expect(
          _contrast(
            theme.inputDecorationTheme.focusedBorder!.borderSide.color,
            palette.surfaceRaised,
          ),
          greaterThanOrEqualTo(3),
          reason: 'The focused input outline must remain visible.',
        );
      },
    );
  }

  testWidgets(
    'resolved dark chip labels, status badges and field text stay readable',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(true),
          home: Scaffold(
            body: Builder(
              builder: (context) => ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Surface body text'),
                        Text(
                          'Surface metadata',
                          style: TextStyle(color: AppPalette.of(context).muted),
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 12,
                    children: [
                      ChoiceChip(
                        label: const Text('Selected route'),
                        selected: true,
                        onSelected: (_) {},
                      ),
                      ChoiceChip(
                        label: const Text('Other route'),
                        selected: false,
                        onSelected: (_) {},
                      ),
                    ],
                  ),
                  const Wrap(
                    spacing: 12,
                    children: [
                      StatusChip('Verified'),
                      StatusChip('Expired'),
                      StatusChip('Under Review'),
                    ],
                  ),
                  const TextField(
                    decoration: InputDecoration(
                      labelText: 'Driver licence',
                      hintText: 'Enter a reference',
                      errorText: 'Review this required field',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Surface body text',
        'Surface metadata',
        'Selected route',
        'Other route',
        'Verified',
        'Expired',
        'Under Review',
        'Driver licence',
        'Review this required field',
      ]) {
        _expectReadableText(tester, find.text(label).first, label);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'map caption, legend and zoom controls remain visible in dark mode',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(true),
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(20),
              child: IllustratedRouteMap(
                height: 320,
                label: 'DARK MAP CAPTION',
                showBus: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      _expectReadableText(tester, find.text('DARK MAP CAPTION'), 'Map caption');
      _expectReadableText(
        tester,
        find.text('Route illustration'),
        'Map legend',
      );
      for (final tooltip in [
        'Zoom route preview in',
        'Zoom route preview out',
      ]) {
        final icon = find
            .descendant(
              of: find.byTooltip(tooltip),
              matching: find.byType(Icon),
            )
            .first;
        final widget = tester.widget<Icon>(icon);
        final foreground =
            widget.color ?? IconTheme.of(tester.element(icon)).color!;
        expect(
          _contrast(foreground, _paintedBackground(tester.element(icon))),
          greaterThanOrEqualTo(3),
          reason: tooltip,
        );
      }
      await tester.tap(find.byTooltip('Zoom route preview in'));
      await tester.pumpAndSettle();
      _expectReadableText(
        tester,
        find.text('DARK MAP CAPTION'),
        'Map caption after zoom',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final role in _rolePages.keys) {
    testWidgets(
      '${role.label}: every dark workspace page fits at 360px and 200% text',
      (tester) async {
        _narrowDisplay(tester);
        final state = AppState()
          ..setDarkMode(true)
          ..signIn(role);
        addTearDown(state.dispose);
        await tester.pumpWidget(_workspaceApp(state, role, textScale: 2));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${role.label} Dashboard',
        );
        _expectReadableText(
          tester,
          find.byKey(const ValueKey('workspace-page-title')),
          '${role.label} Dashboard heading',
        );
        if (role == UserRole.schoolAdmin) {
          await _scrollTo(tester, find.text('School announcements'));
          await _scrollTo(
            tester,
            find.text(state.visibleAnnouncements.take(2).last.title),
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'Complete dark school dashboard',
          );
        }
        for (final page in _rolePages[role]!.skip(1)) {
          await _navigate(tester, page);
          final title = find.byKey(const ValueKey('workspace-page-title'));
          expect(tester.widget<Text>(title).data, page);
          _expectReadableText(tester, title, '${role.label} $page heading');
          expect(find.byType(AppBar), findsOneWidget);
          expect(tester.takeException(), isNull, reason: '${role.label} $page');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'dark password and OTP errors remain readable through real sign-in',
    (tester) async {
      _narrowDisplay(tester);
      final state = AppState()..setDarkMode(true);
      addTearDown(state.dispose);
      await tester.pumpWidget(SarathyApp(state: state));
      await tester.tap(find.text('Let’s get started'));
      await tester.pumpAndSettle();
      _expectReadableText(
        tester,
        find.text('Fleet Manager'),
        'Selected account role',
      );
      _expectReadableText(
        tester,
        find.text('Driver'),
        'Unselected account role',
      );
      await tester.enterText(find.byType(TextField).at(1), 'wrong-password');
      await _scrollTo(tester, find.text('Sign in'));
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      final error = find.text('Check your account details and try again.');
      await _scrollTo(tester, error);
      _expectReadableText(tester, error, 'Password validation');
      expect(state.role, isNull);
      await tester.enterText(find.byType(TextField).at(1), 'Sarathy@123');
      await _scrollTo(tester, find.text('Sign in'));
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Verify your account.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '111111');
      await _scrollTo(tester, find.text('Verify and continue'));
      await tester.tap(find.text('Verify and continue'));
      await tester.pumpAndSettle();
      final otpError = find.text('Enter the demo code 246810.');
      await _scrollTo(tester, otpError);
      _expectReadableText(tester, otpError, 'OTP validation');
      expect(state.role, isNull);
      await tester.enterText(find.byType(TextField).first, '246810');
      await _scrollTo(tester, find.text('Verify and continue'));
      await tester.tap(find.text('Verify and continue'));
      await tester.pumpAndSettle();
      expect(state.role, UserRole.fleetManager);
      expect(
        Theme.of(
          tester.element(find.byKey(const ValueKey('workspace-page-title'))),
        ).brightness,
        Brightness.dark,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'dark school forms, dropdowns and reason dialog keep readable controls',
    (tester) async {
      _narrowDisplay(tester);
      final state = AppState()
        ..setDarkMode(true)
        ..signIn(UserRole.schoolAdmin);
      final trip = state.trip('TRP-1042')
        ..status = TripStatus.completionPending
        ..driverCompletion = true;
      addTearDown(state.dispose);
      await tester.pumpWidget(
        _workspaceApp(state, UserRole.schoolAdmin, textScale: 2),
      );
      await tester.pumpAndSettle();
      await _navigate(tester, 'Staff Management');
      await _scrollTo(tester, find.text('Invite staff'));
      await tester.tap(find.text('Invite staff'));
      await tester.pumpAndSettle();
      _expectReadableText(
        tester,
        find.text('Invite transport staff'),
        'Invitation form heading',
      );
      final staffRole = find.byType(DropdownButtonFormField<UserRole>);
      await _scrollTo(tester, staffRole);
      await tester.tap(staffRole);
      await tester.pumpAndSettle();
      _expectReadableText(
        tester,
        find.text('Attendant').last,
        'Open staff role dropdown',
      );
      await tester.tap(find.text('Attendant').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Dark staff invitation');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _navigate(tester, 'Students & Parents');
      await _scrollTo(tester, find.text('Register student'));
      await tester.tap(find.text('Register student'));
      await tester.pumpAndSettle();
      _expectReadableText(
        tester,
        find.text('Register student').first,
        'Student form heading',
      );
      expect(find.widgetWithText(TextField, 'Student name'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Dark student form');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _navigate(tester, 'Fleet & Vehicles');
      await _scrollTo(tester, find.text('Register vehicle'));
      await tester.tap(find.text('Register vehicle'));
      await tester.pumpAndSettle();
      _expectReadableText(
        tester,
        find.text('Step 1 of 5 · Vehicle details'),
        'Vehicle wizard heading',
      );
      expect(tester.takeException(), isNull, reason: 'Dark vehicle wizard');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _navigate(tester, 'Trip Scheduling');
      await _scrollTo(tester, find.text('Pending completion (1)'));
      await tester.tap(find.text('Pending completion (1)'));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('Resolve with recorded reason'));
      await tester.tap(find.text('Resolve with recorded reason'));
      await tester.pumpAndSettle();
      _expectReadableText(
        tester,
        find.text('Resolve pending completion'),
        'Reason dialog heading',
      );
      final dialog = find.byType(AlertDialog);
      final reason = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      await tester.enterText(
        reason,
        'Attendant device unavailable; checked with school.',
      );
      await tester.tap(
        find.descendant(
          of: dialog,
          matching: find.widgetWithText(FilledButton, 'Save'),
        ),
      );
      await tester.pumpAndSettle();
      expect(trip.status, TripStatus.completed);
      expect(trip.attendantCompletion, isFalse);
      expect(
        tester.takeException(),
        isNull,
        reason: 'Dark completion reason dialog',
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}

void _narrowDisplay(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _workspaceApp(AppState state, UserRole role, {double textScale = 1}) {
  final home = switch (role) {
    UserRole.schoolAdmin => SchoolAdminScreen(state: state),
    UserRole.fleetManager => FleetManagerHomeScreen(state: state),
    UserRole.driver => DriverHomeScreen(state: state),
    UserRole.attendant => AttendantHomeScreen(state: state),
    UserRole.parent => ParentHomeScreen(state: state),
  };
  return MaterialApp(
    theme: buildTheme(true),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  );
}

Future<void> _navigate(WidgetTester tester, String page) async {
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
  final destination = find.byKey(ValueKey('workspace-nav-$page'));
  await tester.scrollUntilVisible(
    destination,
    180,
    scrollable: scrollable,
    maxScrolls: 40,
  );
  await Scrollable.ensureVisible(tester.element(destination), alignment: .5);
  await tester.pumpAndSettle();
  await tester.tap(destination);
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  final scrollable = find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: scrollable,
    maxScrolls: 100,
  );
  await tester.pumpAndSettle();
}

/// Checks the effective RichText style produced by Flutter, including inherited
/// defaults and state-resolved chip/button label colours.
void _expectReadableText(WidgetTester tester, Finder text, String reason) {
  expect(text, findsOneWidget, reason: reason);
  final richText = find
      .descendant(of: text, matching: find.byType(RichText))
      .first;
  final span = tester.widget<RichText>(richText).text;
  final style = span.style;
  final foreground = style?.foreground?.color ?? style?.color;
  expect(foreground, isNotNull, reason: '$reason must resolve a text colour');
  expect(
    _contrast(foreground!, _paintedBackground(tester.element(text))),
    greaterThanOrEqualTo(4.5),
    reason: reason,
  );
}

Color _paintedBackground(Element element) {
  final layers = <Color>[];
  Color? decorationColor(Decoration? decoration) => switch (decoration) {
    BoxDecoration() => decoration.color,
    ShapeDecoration() => decoration.color,
    _ => null,
  };
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    final color = switch (widget) {
      Container() => widget.color ?? decorationColor(widget.decoration),
      DecoratedBox() => decorationColor(widget.decoration),
      Ink() => decorationColor(widget.decoration),
      Material() => widget.color,
      Scaffold() => widget.backgroundColor,
      _ => null,
    };
    if (color != null && color.a > 0) layers.add(color);
    return color == null || color.a < 1;
  });
  var result = Theme.of(element).scaffoldBackgroundColor;
  for (final layer in layers.reversed) {
    result = Color.alphaBlend(layer, result);
  }
  return result;
}

double _contrast(Color foreground, Color background) {
  final opaque = Color.alphaBlend(foreground, background);
  final a = opaque.computeLuminance(), b = background.computeLuminance();
  return (math.max(a, b) + .05) / (math.min(a, b) + .05);
}
