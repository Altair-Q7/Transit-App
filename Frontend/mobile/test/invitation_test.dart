import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schooldemo/app.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';

void main() {
  late AppState state;
  setUp(() => state = AppState()..signIn(UserRole.schoolAdmin));
  tearDown(() => state.dispose());

  DemoInvitation inviteStaff([UserRole role = UserRole.attendant]) {
    expect(
      state.inviteStaff(
        name: 'Lina Joseph',
        email: 'Lina@School.demo',
        phone: '9000000098',
        staffRole: role,
      ),
      isNull,
    );
    return state.invitationFor(state.staff.last.id)!;
  }

  String? accept(
    DemoInvitation invitation, {
    String contact = 'lina@school.demo',
    String otp = '246810',
  }) => state.acceptInvitation(
    code: invitation.code,
    contact: contact,
    otp: otp,
    password: 'Lina@12345',
  );

  test(
    'invitations bind to an existing contact, expire and cannot be reused',
    () {
      final invitation = inviteStaff();
      expect(
        state.matchingInvitation(invitation.code, 'somebody@school.demo'),
        isNull,
      );
      expect(accept(invitation, otp: '111111'), isNotNull);
      expect(invitation.accepted, isFalse);
      state.signOut();
      state.signIn(UserRole.attendant, accountId: invitation.accountId);
      expect(
        state.role,
        isNull,
        reason: 'An unactivated account cannot sign in.',
      );
      expect(accept(invitation, contact: ' LINA@SCHOOL.DEMO '), isNull);
      expect(state.passwordFor(invitation.accountId), 'Lina@12345');
      expect(state.member(invitation.accountId).contactVerified, isTrue);
      expect(state.member(invitation.accountId).status, 'Not Submitted');
      expect(accept(invitation), isNotNull);
      state.signIn(UserRole.schoolAdmin);
      expect(
        state.inviteAdministrator('Second Administrator', 'second@school.demo'),
        isNull,
      );
      final expired = state.invitationFor('admin-2')!;
      expired.expiresAt = state.today.subtract(const Duration(minutes: 1));
      expect(state.matchingInvitation(expired.code, expired.email), isNull);
    },
  );

  test(
    'normalised contacts are unique across staff, guardians and administrators',
    () {
      final count = state.staff.length;
      expect(
        state.inviteStaff(
          name: 'Duplicate',
          email: ' RAMESH@STCARLOS.DEMO ',
          phone: '9000000098',
          staffRole: UserRole.driver,
        ),
        isNotNull,
      );
      expect(
        state.inviteStaff(
          name: 'Duplicate',
          email: 'another@school.demo',
          phone: '9000000011',
          staffRole: UserRole.driver,
        ),
        isNotNull,
      );
      expect(
        state.inviteStaff(
          name: 'Duplicate',
          email: 'another@school.demo',
          phone: '+91 90000 00011',
          staffRole: UserRole.driver,
        ),
        isNotNull,
      );
      expect(
        state.inviteGuardian(
          name: 'Duplicate',
          email: ' ADMIN@STCARLOS.DEMO ',
          phone: '9000000097',
          childId: 'child-1',
        ),
        isNotNull,
      );
      expect(
        state.inviteAdministrator('Duplicate', 'FLEET@STCARLOS.DEMO'),
        isNotNull,
      );
      expect(state.staff.length, count);
      expect(
        state.matchesAccountContact('driver-1', '0091 9000000011'),
        isTrue,
      );
      expect(state.matchesAccountContact('admin-1', '9000000001'), isTrue);
    },
  );

  test(
    'an activated Fleet Manager remains restricted until independent school review',
    () {
      final invitation = inviteStaff(UserRole.fleetManager);
      expect(accept(invitation), isNull);
      state.signIn(UserRole.fleetManager, accountId: invitation.accountId);
      expect(state.isStaffWorkspaceEligible, isFalse);
      expect(state.canManageFleet, isFalse);
      expect(state.recordOdometer('bus-1', 50000), isNotNull);
      expect(
        state.submitStaffReview(invitation.accountId, identity: 'DEMO-ID-LINA'),
        isNull,
      );
      expect(state.member(invitation.accountId).status, 'Submitted');
      expect(state.canManageFleet, isFalse);
      state.signIn(UserRole.schoolAdmin);
      expect(
        state.reviewStaff(
          invitation.accountId,
          approve: true,
          reason: 'Submitted fictional identity reviewed',
        ),
        isNull,
      );
      state.signIn(UserRole.fleetManager, accountId: invitation.accountId);
      expect(state.canManageFleet, isTrue);
    },
  );

  test('suspended staff cannot clear suspension through self-submission', () {
    state.signIn(UserRole.driver, accountId: 'driver-3');
    expect(state.isStaffWorkspaceEligible, isFalse);
    expect(
      state.submitStaffReview(
        'driver-3',
        identity: 'DEMO-ID',
        licence: 'DEMO-LICENCE',
        expiry: DateTime(2028),
      ),
      isNotNull,
    );
    expect(state.member('driver-3').status, 'Suspended');
  });

  test(
    'guardian activation verifies contact without approving a child relationship',
    () {
      expect(
        state.inviteGuardian(
          name: 'Lina Joseph',
          email: 'lina@school.demo',
          phone: '9000000098',
          childId: 'child-1',
        ),
        isNull,
      );
      final guardian = state.guardians.last;
      final invitation = state.invitationFor(guardian.id)!;
      expect(accept(invitation), isNull);
      expect(guardian.contactVerified, isTrue);
      expect(guardian.approvedChildIds, isEmpty);
      state.signIn(UserRole.parent, accountId: guardian.id);
      expect(state.role, isNull);
      state.signIn(UserRole.schoolAdmin);
      expect(
        state.updateGuardianLink(guardian.id, 'child-1', approved: true),
        isNull,
      );
      state.signIn(UserRole.parent, accountId: guardian.id);
      expect(state.approvedChildren.single.id, 'child-1');
    },
  );

  test(
    'administrator contact acceptance does not silently activate the account',
    () {
      expect(
        state.inviteAdministrator('Second Administrator', 'lina@school.demo'),
        isNull,
      );
      final invitation = state.invitationFor('admin-2')!;
      expect(accept(invitation), isNull);
      expect(state.schoolAdministrators.last.active, isFalse);
      state.signIn(UserRole.schoolAdmin, accountId: 'admin-2');
      expect(state.role, isNull);
      state.signIn(UserRole.schoolAdmin);
      expect(state.setAdministratorActive('admin-2', true), isNull);
    },
  );

  test('role selection cannot turn a driver account into a Fleet Manager', () {
    state.signIn(UserRole.fleetManager, accountId: 'driver-1');
    expect(state.role, isNull);
    expect(state.canManageFleet, isFalse);
  });

  test('replacement submission cannot remove active crew trip controls', () {
    state.signIn(UserRole.driver, accountId: 'driver-2');
    expect(state.trip('TRP-1043').tracking, isTrue);
    expect(
      state.submitStaffReview(
        'driver-2',
        identity: 'Replacement',
        licence: 'DEMO-LICENCE',
        expiry: DateTime(2028),
      ),
      contains('active trip'),
    );
    expect(state.member('driver-2').status, 'Verified');
    expect(state.isStaffWorkspaceEligible, isTrue);
  });

  testWidgets(
    'dark invitation activation creates a restricted personal profile, then submits own documents',
    (tester) async {
      final invitation = inviteStaff();
      state.signOut();
      state.setDarkMode(true);
      await tester.pumpWidget(SarathyApp(state: state));
      await tester.tap(find.text('Let’s get started'));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Activate invited account'));
      await tester.tap(find.text('Activate invited account'));
      await tester.pumpAndSettle();
      Finder field(String label) => find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == label,
      );
      await tester.enterText(field('School invitation code'), invitation.code);
      await tester.enterText(field('Invited email or phone'), invitation.email);
      await reveal(tester, find.text('Verify invitation'));
      await tester.tap(find.text('Verify invitation'));
      await tester.pumpAndSettle();
      await tester.enterText(field('6-digit verification code'), '246810');
      await tester.tap(find.text('Verify and continue'));
      await tester.pumpAndSettle();
      await tester.enterText(field('New password'), 'Lina@12345');
      await tester.enterText(field('Confirm password'), 'Lina@12345');
      await reveal(tester, find.text('Activate invited account'));
      await tester.tap(find.text('Activate invited account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open my profile & documents'));
      await tester.pumpAndSettle();
      expect(find.text('Profile & Documents'), findsOneWidget);
      expect(find.byTooltip('Open navigation'), findsNothing);
      await tester.tap(find.text('My profile & documents'));
      await tester.pumpAndSettle();
      final identity = find.byKey(const ValueKey('staff-identity-input'));
      await reveal(tester, identity);
      await tester.enterText(identity, 'DEMO-IDENTITY-LINA');
      final submit = find.byKey(const ValueKey('submit-own-staff-documents'));
      await reveal(tester, submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(state.member(invitation.accountId).status, 'Submitted');
      expect(state.isStaffWorkspaceEligible, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
}
