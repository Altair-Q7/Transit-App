import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schooldemo/core/theme.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';
import 'package:schooldemo/features/account/staff_documents_screen.dart';

Widget _app(AppState state, {double scale = 1}) => MaterialApp(
  theme: buildTheme(true),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: StaffDocumentsScreen(state: state),
);

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String key, String value) async {
  final finder = find.byKey(ValueKey(key));
  await _reveal(tester, finder);
  await tester.enterText(finder, value);
  await tester.pump();
}

void main() {
  testWidgets(
    'driver submits own renewed records in dark mode with enlarged text',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = AppState()..signIn(UserRole.driver, accountId: 'driver-1');
      final otherIdentity = state.member('driver-2').identityDocument;
      await tester.pumpWidget(_app(state, scale: 2));
      await tester.pumpAndSettle();
      expect(find.text('My documents'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _fill(tester, 'staff-identity-input', 'DEMO-IDENTITY-RENEWED');
      await _fill(tester, 'staff-licence-input', 'DEMO-LICENCE-RENEWED');
      await _fill(tester, 'staff-licence-expiry-input', '2028-12-31');
      final submit = find.byKey(const ValueKey('submit-own-staff-documents'));
      await _reveal(tester, submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      final holder = state.member('driver-1');
      expect(holder.identityDocument, 'DEMO-IDENTITY-RENEWED');
      expect(holder.licence, 'DEMO-LICENCE-RENEWED');
      expect(holder.licenceExpiry, DateTime(2028, 12, 31));
      expect(holder.status, 'Submitted');
      expect(holder.eligible, isFalse);
      expect(state.member('driver-2').identityDocument, otherIdentity);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );

  testWidgets('Fleet Manager submits own identity without a driver licence', (
    tester,
  ) async {
    final state = AppState()..signIn(UserRole.fleetManager);
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('staff-licence-input')), findsNothing);
    await _fill(tester, 'staff-identity-input', 'DEMO-MANAGER-IDENTITY');
    final submit = find.byKey(const ValueKey('submit-own-staff-documents'));
    await _reveal(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(state.member('manager-1').identityDocument, 'DEMO-MANAGER-IDENTITY');
    expect(state.member('manager-1').status, 'Submitted');
    expect(state.member('driver-1').status, 'Verified');
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('parent and school administrator cannot open staff records', (
    tester,
  ) async {
    for (final role in [UserRole.parent, UserRole.schoolAdmin]) {
      final state = AppState()..signIn(role);
      await tester.pumpWidget(_app(state));
      await tester.pumpAndSettle();
      expect(find.text('Staff profile required'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(
        find.byKey(const ValueKey('submit-own-staff-documents')),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    }
  });

  testWidgets(
    'suspended staff retain read-only documents without self approval',
    (tester) async {
      final state = AppState()..signIn(UserRole.driver, accountId: 'driver-3');
      await tester.pumpWidget(_app(state));
      await tester.pumpAndSettle();
      final submit = find.byKey(const ValueKey('submit-own-staff-documents'));
      await _reveal(tester, submit);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(state.member('driver-3').status, 'Suspended');
      expect(state.member('driver-3').eligible, isFalse);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );

  testWidgets('impossible calendar dates do not replace a verified licence', (
    tester,
  ) async {
    final state = AppState()..signIn(UserRole.driver);
    final previous = state.member('driver-1').licenceExpiry;
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    await _fill(tester, 'staff-licence-expiry-input', '2028-02-31');
    final submit = find.byKey(const ValueKey('submit-own-staff-documents'));
    await _reveal(tester, submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(state.member('driver-1').licenceExpiry, previous);
    expect(state.member('driver-1').status, 'Verified');
    expect(
      find.text('Enter a real licence expiry date in YYYY-MM-DD format.'),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('changing to a non-staff account removes document form access', (
    tester,
  ) async {
    final state = AppState()..signIn(UserRole.driver);
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    state.signIn(UserRole.parent);
    await tester.pumpAndSettle();
    expect(find.text('Staff profile required'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Personal records for Ramesh Kumar'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
}
