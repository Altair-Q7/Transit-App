import 'package:flutter_test/flutter_test.dart';
import 'package:schooldemo/data/app_state.dart';
import 'package:schooldemo/data/models.dart';

void main() {
  late AppState state;
  setUp(() => state = AppState());
  tearDown(() => state.dispose());
  void ready(String id) {
    final t = state.trip(id);
    state.signIn(UserRole.driver, accountId: t.driverId);
    expect(state.confirmPresence(id, UserRole.driver), isNull);
    state.signIn(UserRole.attendant, accountId: t.attendantId);
    expect(state.confirmPresence(id, UserRole.attendant), isNull);
    state.signIn(UserRole.driver, accountId: t.driverId);
  }

  test(
    'own independent confirmations survive switching accounts and gate start',
    () {
      state.signIn(UserRole.driver);
      expect(state.startTrip('TRP-1042'), isNotNull);
      expect(state.confirmPresence('TRP-1042', UserRole.attendant), isNotNull);
      expect(state.trip('TRP-1042').attendantConfirmed, isFalse);
      ready('TRP-1042');
      expect(state.startTrip('TRP-1042'), isNull);
      expect(state.confirmCompletion('TRP-1042', UserRole.driver), isNull);
      expect(state.trip('TRP-1042').status, TripStatus.completionPending);
      expect(state.trip('TRP-1042').tracking, isTrue);
      state.signIn(UserRole.attendant);
      expect(state.confirmCompletion('TRP-1042', UserRole.attendant), isNull);
      expect(state.trip('TRP-1042').status, TripStatus.completed);
      expect(state.trip('TRP-1042').tracking, isFalse);
    },
  );
  test(
    'missing, expired and unverified required documents block initiation',
    () {
      final t = state.trip('TRP-1042');
      state.documents.removeWhere(
        (d) => d.vehicleId == 'bus-1' && d.name == 'Insurance',
      );
      expect(state.assignmentError(t), contains('Insurance'));
      state.documents.add(
        VehicleDocument(
          id: 'test',
          vehicleId: 'bus-1',
          name: 'Insurance',
          number: 'x',
          expiry: state.today.subtract(const Duration(days: 1)),
          status: 'Verified',
          asset: '',
        ),
      );
      expect(state.assignmentError(t), isNotNull);
      final d = state.documents.last;
      d.expiry = state.today.add(const Duration(days: 300));
      d.status = 'Under Review';
      expect(state.assignmentError(t), isNotNull);
    },
  );
  test('overlap is blocked independently for bus, driver and attendant', () {
    state.signIn(UserRole.fleetManager);
    final existing = state.trip('TRP-1042');
    for (final resource in ['bus', 'driver', 'attendant']) {
      final next = DemoTrip(
        id: 'new-$resource',
        routeId: 'route-1',
        vehicleId: resource == 'bus' ? 'bus-1' : 'bus-2',
        driverId: resource == 'driver' ? 'driver-1' : 'driver-2',
        attendantId: resource == 'attendant' ? 'attendant-1' : 'attendant-2',
        title: 'Conflict',
        startTime: existing.startTime,
        endTime: existing.endTime,
      );
      // Remove the second fixture so each individual conflict is isolated.
      final second = state.trips.removeAt(
        state.trips.indexWhere((t) => t.id == 'TRP-1043'),
      );
      expect(state.saveTrip(next), contains('overlaps'));
      state.trips.add(second);
    }
  });
  test(
    'pending completion prevents next active assignment and needs school resolution',
    () {
      ready('TRP-1042');
      state.startTrip('TRP-1042');
      state.confirmCompletion('TRP-1042', UserRole.driver);
      final next = state.trip('TRP-1044');
      next.driverConfirmed = true;
      next.attendantConfirmed = true;
      next.status = TripStatus.ready;
      expect(state.startTrip(next.id), contains('active trip'));
      state.signIn(UserRole.fleetManager);
      expect(
        state.confirmCompletion('TRP-1042', UserRole.attendant),
        isNotNull,
      );
    },
  );
  test(
    'vehicle and staff ineligibility cannot be bypassed by selecting a schedule',
    () {
      state.signIn(UserRole.driver, accountId: 'driver-3');
      expect(state.confirmPresence('TRP-1045', UserRole.driver), isNotNull);
      expect(state.trip('TRP-1045').driverConfirmed, isFalse);
      state.signIn(UserRole.fleetManager);
      state.renewDocument('doc-5');
      expect(
        state.documents.firstWhere((d) => d.id == 'doc-5').status,
        'Under Review',
      );
      expect(state.vehicle('bus-3').eligible, isFalse);
    },
  );
  test('parent scopes linked children, trips and notification audiences', () {
    state.signIn(UserRole.parent, accountId: 'parent-3');
    expect(state.approvedChildren.map((c) => c.id), ['child-3']);
    expect(state.ownTrips.every((t) => t.routeId == 'route-3'), isTrue);
    state.setSelectedChild('child-1');
    expect(state.selectedChild.id, 'child-3');
    expect(
      state.reportIncident(
        tripId: 'TRP-1045',
        type: 'Delayed',
        description: 'x',
      ),
      isNotNull,
    );
  });
  test(
    'offline simulation keeps confirmed sample stable and flushes buffered points',
    () {
      final time = state.locationUpdatedAt('TRP-1043'),
          progress = state.routeProgress('TRP-1043');
      state.setConnected(false);
      state.advanceDemoLocation('TRP-1043');
      state.advanceDemoLocation('TRP-1043');
      expect(state.locationUpdatedAt('TRP-1043'), time);
      expect(state.routeProgress('TRP-1043'), progress);
      expect(state.bufferedLocations('TRP-1043'), 2);
      state.setConnected(true);
      expect(state.bufferedLocations('TRP-1043'), 0);
      expect(state.routeProgress('TRP-1043'), greaterThan(progress));
    },
  );
  test(
    'historical reports are immutable and incident resolution cannot clear completion',
    () {
      state.signIn(UserRole.fleetManager);
      expect(
        state.reportIncident(
          tripId: 'TRP-1036',
          type: 'Breakdown',
          description: 'x',
        ),
        isNotNull,
      );
      expect(state.trip('TRP-1036').status, TripStatus.completed);
      state.reportIncident(
        tripId: 'TRP-1042',
        type: 'Breakdown',
        description: 'pre-trip defect',
      );
      expect(state.trip('TRP-1042').status, TripStatus.scheduled);
    },
  );
  test(
    'driver can write only own associated vehicles and odometer never decreases',
    () {
      state.signIn(UserRole.driver, accountId: 'driver-1');
      expect(state.recordOdometer('bus-3', 60000), isNotNull);
      expect(
        state.recordFuel('bus-3', litres: 10, cost: 1000, odometer: 60000),
        isNotNull,
      );
      expect(
        state.recordInspection('bus-3', details: 'test', passed: true),
        isNotNull,
      );
      expect(state.recordOdometer('bus-1', 10), isNotNull);
      expect(
        state.recordInspection('bus-1', details: 'Brake defect', passed: false),
        isNull,
      );
      expect(state.vehicle('bus-1').eligible, isFalse);
    },
  );
  test(
    'recurring schedules generate separate records atomically and retain history',
    () {
      state.signIn(UserRole.fleetManager);
      final before = state.trips.length;
      final start = state.today.add(const Duration(days: 2));
      final template = DemoTrip(
        id: 'repeat',
        routeId: 'route-1',
        vehicleId: 'bus-1',
        driverId: 'driver-1',
        attendantId: 'attendant-1',
        title: 'Repeat',
        startTime: DateTime(start.year, start.month, start.day, 9),
        endTime: DateTime(start.year, start.month, start.day, 10),
      );
      expect(
        state.saveRecurringTrips(template, start.add(const Duration(days: 3)), {
          1,
          2,
          3,
          4,
          5,
          6,
          7,
        }),
        isNull,
      );
      expect(state.trips.length, before + 4);
      expect(state.trip('TRP-1036').status, TripStatus.completed);
    },
  );
}
