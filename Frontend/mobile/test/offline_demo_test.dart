import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';
import 'package:schooldemo/data/offline_demo_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);
  late Directory folder;
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('sarathy-offline-demo-');
  });
  tearDown(() async {
    if (folder.existsSync()) await folder.delete(recursive: true);
  });

  Future<Database> database() => databaseFactoryFfi.openDatabase(
    '${folder.path}/demo.db',
    options: OpenDatabaseOptions(singleInstance: false),
  );
  Future<AppState> open() => AppState.loadOfflineDemo(
    store: SqliteOfflineDemoStore(databaseProvider: database),
  );
  Future<void> close(AppState state) async {
    await state.closeOfflineDemo();
    state.dispose();
  }

  test(
    'one persisted school connects administration, both crew and parent across restarts',
    () async {
      var state = await open();
      expect(state.offlineDemo, isTrue);
      expect(state.serverMode, isFalse);
      state.signIn(UserRole.schoolAdmin);
      expect(
        await state.saveAnnouncement(
          title: 'Offline school notice',
          message: 'Morning gate is open.',
          routeId: 'route-1',
        ),
        isNull,
      );
      expect(
        await state.setSchoolProfileName('St. Carlos Offline Demonstration'),
        isNull,
      );
      state.signOut();
      state.signIn(UserRole.driver);
      expect(await state.confirmPresence('TRP-1042', UserRole.driver), isNull);
      expect(
        await state.confirmPresence('TRP-1042', UserRole.attendant),
        isNotNull,
      );
      state.signOut();
      await close(state);

      state = await open();
      expect(
        state.role,
        isNull,
        reason: 'Cold starts still require an account login',
      );
      expect(state.schoolName, 'St. Carlos Offline Demonstration');
      expect(state.trip('TRP-1042').driverConfirmed, isTrue);
      state.signIn(UserRole.attendant);
      expect(
        await state.confirmPresence('TRP-1042', UserRole.attendant),
        isNull,
      );
      state.signOut();
      state.signIn(UserRole.driver);
      expect(await state.startTrip('TRP-1042'), isNull);
      state.advanceDemoLocation('TRP-1042');
      final progress = state.routeProgress('TRP-1042');
      expect(
        await state.confirmCompletion('TRP-1042', UserRole.driver),
        isNull,
      );
      expect(state.trip('TRP-1042').status, TripStatus.completionPending);
      state.signOut();
      state.signIn(UserRole.parent);
      expect(
        state.visibleAnnouncements.any(
          (a) => a.title == 'Offline school notice',
        ),
        isTrue,
      );
      expect(
        state.ownTrips.any(
          (t) => t.id == 'TRP-1042' && t.status == TripStatus.completionPending,
        ),
        isTrue,
      );
      expect(state.routeProgress('TRP-1042'), progress);
      state.signOut();
      await close(state);

      state = await open();
      state.signIn(UserRole.attendant);
      expect(
        await state.confirmCompletion('TRP-1042', UserRole.attendant),
        isNull,
      );
      state.signOut();
      state.signIn(UserRole.fleetManager);
      expect(state.trip('TRP-1042').status, TripStatus.completed);
      expect(state.audit.any((e) => e.action == 'Trip started'), isTrue);
      await close(state);
      state = await open();
      expect(state.trip('TRP-1042').status, TripStatus.completed);
      expect(state.trip('TRP-1042').driverCompletion, isTrue);
      expect(state.trip('TRP-1042').attendantCompletion, isTrue);
      await close(state);
    },
  );

  test(
    'invited account password and independent review survive process recreation',
    () async {
      var state = await open();
      state.signIn(UserRole.schoolAdmin);
      expect(
        await state.inviteStaff(
          name: 'Offline Attendant',
          email: 'offline@school.demo',
          phone: '9000000101',
          staffRole: UserRole.attendant,
        ),
        isNull,
      );
      final id = state.staff.last.id;
      final code = state.invitationFor(id)!.code;
      state.signOut();
      expect(
        state.acceptInvitation(
          code: code,
          contact: 'offline@school.demo',
          otp: '000000',
          password: 'Chosen@123',
        ),
        isNotNull,
      );
      expect(
        state.acceptInvitation(
          code: code,
          contact: 'offline@school.demo',
          otp: '246810',
          password: 'Chosen@123',
        ),
        isNull,
      );
      state.signIn(UserRole.attendant, accountId: id);
      expect(
        await state.submitStaffReview(
          id,
          identity: 'Fictional staff identity reference',
        ),
        isNull,
      );
      state.signOut();
      await close(state);
      state = await open();
      expect(state.passwordFor(id), 'Chosen@123');
      expect(state.matchesAccountContact(id, 'OFFLINE@SCHOOL.DEMO'), isTrue);
      expect(state.matchingInvitation(code, 'offline@school.demo'), isNull);
      expect(state.member(id).status, 'Submitted');
      state.signIn(UserRole.schoolAdmin);
      expect(
        await state.reviewStaff(
          id,
          approve: true,
          reason: 'Offline school review',
        ),
        isNull,
      );
      state.setDarkMode(true);
      await close(state);
      state = await open();
      state.signIn(UserRole.attendant, accountId: id);
      expect(state.isStaffWorkspaceEligible, isTrue);
      expect(
        state.member(id).identityDocument,
        'Fictional staff identity reference',
      );
      expect(state.darkMode, isTrue);
      await close(state);
    },
  );

  test(
    'notifications retain separate read state for each demo account',
    () async {
      var state = await open();
      state.signIn(UserRole.parent, accountId: 'parent-1');
      state.markNotificationRead('notif-1');
      expect(state.visibleNotifications.single.read, isTrue);
      state.signOut();
      state.signIn(UserRole.parent, accountId: 'parent-2');
      expect(state.visibleNotifications.single.read, isFalse);
      await close(state);
      state = await open();
      state.signIn(UserRole.parent); // The default account must retain reads too.
      expect(state.visibleNotifications.single.read, isTrue);
      state.signOut();
      state.signIn(UserRole.parent, accountId: 'parent-2');
      expect(state.visibleNotifications.single.read, isFalse);
      await close(state);
    },
  );

  test(
    'corrupt stored bytes are retained before the seeded school recovers',
    () async {
      var state = await open();
      await close(state);
      final db = await database();
      await db.update('demo_workspace', {'snapshot': '{unreadable-demo-data'});
      await db.close();
      state = await open();
      expect(state.offlineRecoveryNotice, contains('retained locally'));
      expect(state.vehicles, hasLength(3));
      expect(state.schoolAdministrators.single.active, isTrue);
      final inspection = await database();
      expect(
        (await inspection.query('demo_recovery')).single['snapshot'],
        '{unreadable-demo-data',
      );
      await inspection.close();
      await close(state);
      state = await open();
      expect(state.offlineRecoveryNotice, isNull);
      expect(state.vehicles, hasLength(3));
      await close(state);
    },
  );

  test(
    'storage failure is visible and later successful write recovers the whole school',
    () async {
      final db = await database();
      final state = await AppState.loadOfflineDemo(
        store: SqliteOfflineDemoStore(databaseProvider: () async => db),
      );
      await db.execute('PRAGMA query_only=ON');
      state.signIn(UserRole.schoolAdmin);
      await state.setSchoolProfileName('Retain this unsaved demo change');
      await state.flushOfflineDemo();
      expect(state.offlineStorageError, contains('could not be saved'));
      await db.execute('PRAGMA query_only=OFF');
      state.setDarkMode(true);
      await state.flushOfflineDemo();
      expect(state.offlineStorageError, isNull);
      await close(state);
      final reopened = await open();
      expect(reopened.schoolName, 'Retain this unsaved demo change');
      expect(reopened.darkMode, isTrue);
      await close(reopened);
    },
  );

  test(
    'reset restores original accounts and records durably without a server',
    () async {
      var state = await open();
      state.signIn(UserRole.schoolAdmin);
      expect(
        await state.changePassword('Sarathy@123', 'Different@123'),
        isNull,
      );
      await state.saveAnnouncement(
        title: 'Temporary',
        message: 'A local change',
      );
      state.resetDemo();
      await close(state);
      state = await open();
      expect(state.role, isNull);
      expect(state.passwordFor('admin-1'), 'Sarathy@123');
      expect(state.announcements.any((a) => a.title == 'Temporary'), isFalse);
      expect(state.vehicles, hasLength(3));
      expect(state.trip('TRP-1042').status, TripStatus.scheduled);
      await close(state);
    },
  );
}
