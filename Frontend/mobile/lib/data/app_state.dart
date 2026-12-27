import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'api_client.dart';
import 'tracking_service.dart';
import 'models.dart';
import 'offline_demo_store.dart';

part 'school_admin_state.dart';
part 'invitation_state.dart';
part 'connected_state.dart';
part 'offline_demo_state.dart';

/// Shared screen state: explicit offline preview, or authoritative server state.
class AppState extends ChangeNotifier {
  AppState({DateTime? demoTime, this.api})
    : _baseTime = demoTime ?? DateTime(2026, 11, 23, 7, 42) {
    _seed();
    seedAdministration();
  }
  OfflineDemoStore? _offlineStore;
  Future<void> _offlineWrites = Future<void>.value();
  bool _offlineDisposed = false;
  final Map<String, Set<String>> _demoNotificationReads = {};
  String? offlineStorageError, offlineRecoveryNotice;
  bool get offlineDemo => _offlineStore != null;

  /// One durable fictional school per installation, shared by every demo role.
  /// Starting this mode never constructs an API client or requests location.
  static Future<AppState> loadOfflineDemo({OfflineDemoStore? store}) async {
    final persistence = store ?? SqliteOfflineDemoStore();
    AppState state;
    try {
      final saved = await persistence.read();
      state = AppState(
        demoTime: saved == null
            ? null
            : DateTime.parse(saved['clock'] as String),
      );
      if (saved != null) state._restoreDemoSnapshot(saved);
    } catch (error) {
      if (error is! FormatException &&
          error is! TypeError &&
          error is! RangeError &&
          error is! StateError) {
        await persistence.close();
        rethrow;
      }
      // Keep the original bytes before replacing a corrupt/unsupported record.
      // Storage failures propagate to the retry screen instead of erasing data.
      try {
        await persistence.preserveUnreadableSnapshot();
      } catch (_) {
        await persistence.close();
        rethrow;
      }
      state = AppState();
      state.offlineRecoveryNotice =
          'Saved demo data could not be read. A fresh school was loaded; the '
          'previous snapshot is retained locally for recovery.';
    }
    state._offlineStore = persistence;
    try {
      await persistence.write(state._demoSnapshot());
    } catch (_) {
      state._offlineStore = null;
      await persistence.close();
      rethrow;
    }
    return state;
  }

  Future<void> flushOfflineDemo() => _offlineWrites;

  Future<void> closeOfflineDemo() async {
    final store = _offlineStore;
    _offlineStore = null;
    await _offlineWrites;
    await store?.close();
  }

  @override
  void notifyListeners() {
    final store = _offlineStore;
    if (store != null && !_offlineDisposed) {
      final snapshot =
          jsonDecode(jsonEncode(_demoSnapshot())) as Map<String, dynamic>;
      _offlineWrites = _offlineWrites
          .then((_) => store.write(snapshot))
          .then((_) {
            if (offlineStorageError != null && !_offlineDisposed) {
              offlineStorageError = null;
              super.notifyListeners();
            }
          })
          .catchError((Object error) {
            offlineStorageError =
                'Changes could not be saved on this device. Free some storage and '
                'try another action before closing the app.';
            if (!_offlineDisposed) super.notifyListeners();
          });
    }
    super.notifyListeners();
  }

  String schoolName = 'St. Carlos Higher Secondary School';
  void _changed() => notifyListeners();
  String schoolId = 'SCH-DEMO-001';
  final SarathyApi? api;
  bool get serverMode => api != null;
  bool serverBusy = false, restoringSession = false;
  String? serverError;
  String? _serverName;
  bool persistentDemo = false;
  int revision = 0;
  Map<String, dynamic> lastCommandResult = {};
  final Map<String, String> _commandKeys = {};
  bool appForeground = true;
  Timer? _workspacePoll;
  bool _refreshingWorkspace = false;
  final Map<String, Map<String, dynamic>> liveTracking = {};
  Map<String, dynamic> serverConfig = {};
  DriverTrackingService? gps;

  UserRole? role;
  bool get isSchoolAdmin => role == UserRole.schoolAdmin;
  bool get canManageFleet =>
      (role == UserRole.fleetManager && isStaffWorkspaceEligible) ||
      isSchoolAdmin;
  bool get isStaffWorkspaceEligible {
    if (![
      UserRole.driver,
      UserRole.attendant,
      UserRole.fleetManager,
    ].contains(role)) {
      return true;
    }
    final person = staff.where((s) => s.id == accountId).firstOrNull;
    return person != null &&
        person.role == role &&
        person.contactVerified &&
        person.status == 'Verified';
  }

  final Map<String, DemoInvitation> _invitations = {};
  int _invitationSequence = 0;
  String selectedAdminId = 'admin-1', selectedManagerId = 'manager-1';
  final Map<String, String> staffEmails = {};
  final List<GuardianAccount> guardians = [];
  final List<SchoolAdministrator> schoolAdministrators = [];
  final Map<String, VehicleDraft> vehicleDrafts = {};
  final Map<String, SchoolRoute> routeHistory = {};
  final DateTime _baseTime;
  final DateTime _loadedAt = DateTime.now();
  final Map<String, DateTime> _locationTimes = {};
  final Map<String, int> _buffered = {};
  final Map<String, double> _progress = {};
  DateTime locationUpdatedAt(String tripId) =>
      _locationTimes[tripId] ?? _baseTime.subtract(const Duration(seconds: 10));
  int bufferedLocations(String tripId) => _buffered[tripId] ?? 0;
  double routeProgress(String tripId) =>
      _progress[tripId] ??
      (trip(tripId).status == TripStatus.completed
          ? 1
          : trip(tripId).tracking
          ? 0.48
          : 0);
  void advanceDemoLocation(String tripId) {
    if (serverMode) return;
    final t = trip(tripId);
    if (!t.tracking) return;
    if (!connected) {
      _buffered[tripId] = bufferedLocations(tripId) + 1;
    } else {
      _progress[tripId] = (routeProgress(tripId) + .025).clamp(0, .95);
      _locationTimes[tripId] = today;
      _buffered[tripId] = 0;
    }
    notifyListeners();
  }

  final Map<String, String> _passwords = {};
  String get accountId => role == UserRole.parent
      ? selectedParentId
      : role == UserRole.schoolAdmin
      ? selectedAdminId
      : role == UserRole.fleetManager
      ? selectedManagerId
      : currentStaffId;
  String passwordFor(String id) => _passwords[id] ?? 'Sarathy@123';
  FutureOr<String?> changePassword(String old, String value) {
    if (serverMode) {
      return remotePassword(old, value);
    }
    if (old != passwordFor(accountId)) return 'Current password is incorrect.';
    if (value.length < 8 ||
        !RegExp(r'[0-9]').hasMatch(value) ||
        !RegExp(r'[^a-zA-Z0-9]').hasMatch(value)) {
      return 'Use at least 8 characters, a number and a special character.';
    }
    _passwords[accountId] = value;
    notifyListeners();
    return null;
  }

  void recoverPassword(String id, String value) {
    _passwords[id] = value;
    notifyListeners();
  }

  bool darkMode = false, notificationsEnabled = true, connected = true;
  String language = 'English',
      selectedChildId = 'child-1',
      selectedStaffId = 'driver-1',
      selectedParentId = 'parent-1';
  String get profileName =>
      _serverName ??
      switch (role) {
        UserRole.schoolAdmin =>
          schoolAdministrators.firstWhere((a) => a.id == selectedAdminId).name,
        UserRole.fleetManager =>
          selectedManagerId == 'manager-1'
              ? 'Arun Thomas'
              : member(selectedManagerId).name,
        UserRole.driver || UserRole.attendant => member(currentStaffId).name,
        UserRole.parent =>
          guardians.firstWhere((g) => g.id == selectedParentId).name,
        null => 'Guest',
      };
  String get currentStaffId => selectedStaffId;
  List<LinkedChild> get approvedChildren => children
      .where(
        (c) =>
            c.approved &&
            guardians.any(
              (g) =>
                  g.id == selectedParentId && g.approvedChildIds.contains(c.id),
            ),
      )
      .toList();
  List<Announcement> get visibleAnnouncements => announcements
      .where(
        (a) =>
            a.status == 'Published' &&
            (role != UserRole.parent ||
                a.routeId == null ||
                approvedChildren.any((c) => c.routeId == a.routeId)),
      )
      .toList();
  final List<String> mandatoryDocumentTypes = [
    'Registration certificate',
    'Insurance',
    'Fitness certificate',
  ];
  final List<Vehicle> vehicles = [];
  final List<StaffMember> staff = [];
  final List<SchoolRoute> routes = [];
  final List<DemoTrip> trips = [];
  final List<LinkedChild> children = [];
  final List<Incident> incidents = [];
  final List<Announcement> announcements = [];
  final List<AppNotification> notifications = [];
  final List<VehicleDocument> documents = [];
  final List<MaintenanceRecord> maintenance = [];
  final List<AuditEntry> audit = [];
  DateTime get today => serverMode
      ? DateTime.now()
      : _baseTime.add(DateTime.now().difference(_loadedAt));
  DateTime _at(int hour, int minute, {int day = 0}) {
    final n = today;
    return DateTime(n.year, n.month, n.day + day, hour, minute);
  }

  void _seed() {
    vehicles.addAll([
      Vehicle(
        id: 'bus-1',
        registration: 'KL-07-AB-4821',
        name: 'Bus 01',
        model: 'Tata Starbus',
        seats: 40,
        status: 'Operational',
        odometer: 42850,
        fuelPercent: 68,
      ),
      Vehicle(
        id: 'bus-2',
        registration: 'KL-07-CD-4823',
        name: 'Bus 02',
        model: 'Ashok Leyland Sunshine',
        seats: 40,
        status: 'Operational',
        odometer: 36720,
        fuelPercent: 42,
      ),
      Vehicle(
        id: 'bus-3',
        registration: 'KL-07-EF-4825',
        name: 'Bus 03',
        model: 'Tata Winger',
        seats: 26,
        status: 'Restricted',
        odometer: 51240,
        fuelPercent: 22,
        approved: false,
      ),
    ]);
    staff.addAll([
      StaffMember(
        id: 'driver-1',
        name: 'Ramesh Kumar',
        role: UserRole.driver,
        phone: '+91 9000000011',
        status: 'Verified',
        licence: 'DEMO-DL-001 · valid to 2028',
        vehicleIds: ['bus-1', 'bus-2'],
      ),
      StaffMember(
        id: 'driver-2',
        name: 'Suresh Pillai',
        role: UserRole.driver,
        phone: '+91 9000000012',
        status: 'Verified',
        licence: 'DEMO-DL-002 · valid to 2028',
        vehicleIds: ['bus-2'],
      ),
      StaffMember(
        id: 'driver-3',
        name: 'Bilal Mohammed',
        role: UserRole.driver,
        phone: '+91 9000000013',
        status: 'Suspended',
        licence: 'DEMO-DL-003 · expired',
        vehicleIds: ['bus-3'],
      ),
      StaffMember(
        id: 'attendant-1',
        name: 'Anitha Raj',
        role: UserRole.attendant,
        phone: '+91 9000000021',
        status: 'Verified',
        licence: 'Identity verified by school',
        vehicleIds: ['bus-1', 'bus-2'],
      ),
      StaffMember(
        id: 'attendant-2',
        name: 'Nisha Menon',
        role: UserRole.attendant,
        phone: '+91 9000000022',
        status: 'Verified',
        licence: 'Identity verified by school',
        vehicleIds: ['bus-2'],
      ),
      StaffMember(
        id: 'attendant-3',
        name: 'Mary Thomas',
        role: UserRole.attendant,
        phone: '+91 9000000023',
        status: 'Verified',
        licence: 'Identity verified by school',
        vehicleIds: ['bus-3'],
      ),
    ]);
    routes.addAll([
      SchoolRoute(
        id: 'route-1',
        code: 'R01',
        name: 'Route A · Kakkanad',
        distance: '12.4 km',
        stops: const [
          RouteStop('Vazhakkala Junction', '07:10 AM'),
          RouteStop('Civil Station', '07:22 AM'),
          RouteStop('Kakkanad Town', '07:35 AM'),
          RouteStop('St. Carlos School', '08:00 AM'),
        ],
      ),
      SchoolRoute(
        id: 'route-2',
        code: 'R02',
        name: 'Route B · Edappally',
        distance: '10.8 km',
        stops: const [
          RouteStop('Edappally Junction', '07:15 AM'),
          RouteStop('Padamugal', '07:30 AM'),
          RouteStop('St. Carlos School', '08:00 AM'),
        ],
      ),
      SchoolRoute(
        id: 'route-3',
        code: 'R03',
        name: 'Route C · Thrikkakara',
        distance: '15.2 km',
        stops: const [
          RouteStop('Thrikkakara Temple', '07:00 AM'),
          RouteStop('University Junction', '07:25 AM'),
          RouteStop('St. Carlos School', '08:00 AM'),
        ],
      ),
    ]);
    trips.addAll([
      DemoTrip(
        id: 'TRP-1042',
        routeId: 'route-1',
        vehicleId: 'bus-1',
        driverId: 'driver-1',
        attendantId: 'attendant-1',
        title: 'Morning pickup',
        startTime: _at(7, 30),
        endTime: _at(8, 15),
      ),
      DemoTrip(
        id: 'TRP-1043',
        routeId: 'route-2',
        vehicleId: 'bus-2',
        driverId: 'driver-2',
        attendantId: 'attendant-2',
        title: 'Morning pickup',
        startTime: _at(7, 20),
        endTime: _at(8, 15),
        status: TripStatus.active,
        driverConfirmed: true,
        attendantConfirmed: true,
      ),
      DemoTrip(
        id: 'TRP-1045',
        routeId: 'route-3',
        vehicleId: 'bus-3',
        driverId: 'driver-3',
        attendantId: 'attendant-3',
        title: 'Afternoon drop-off',
        startTime: _at(15, 30),
        endTime: _at(16, 10),
      ),
      DemoTrip(
        id: 'TRP-1044',
        routeId: 'route-1',
        vehicleId: 'bus-1',
        driverId: 'driver-1',
        attendantId: 'attendant-1',
        title: 'Afternoon drop',
        startTime: _at(15, 30),
        endTime: _at(16, 20),
        recurring: true,
      ),
      DemoTrip(
        id: 'TRP-1036',
        routeId: 'route-1',
        vehicleId: 'bus-1',
        driverId: 'driver-1',
        attendantId: 'attendant-1',
        title: 'Afternoon drop',
        startTime: _at(15, 30, day: -1),
        endTime: _at(16, 20, day: -1),
        status: TripStatus.completed,
        driverConfirmed: true,
        attendantConfirmed: true,
        driverCompletion: true,
        attendantCompletion: true,
      ),
    ]);
    children.addAll(const [
      LinkedChild(
        id: 'child-1',
        name: 'Aarav James',
        className: 'Class VIII · A',
        admissionNumber: 'STC-2021-014',
        routeId: 'route-1',
        stop: 'Civil Station',
        initials: 'AM',
        approved: true,
      ),
      LinkedChild(
        id: 'child-3',
        name: 'Ishaan Ali',
        className: 'Class VII · A',
        admissionNumber: 'STC-2022-039',
        routeId: 'route-3',
        stop: 'Thrikkakara Temple',
        initials: 'RN',
        approved: true,
      ),
      LinkedChild(
        id: 'child-2',
        name: 'Diya Menon',
        className: 'Class V · B',
        admissionNumber: 'STC-2023-027',
        routeId: 'route-2',
        stop: 'Edappally Junction',
        initials: 'DM',
        approved: true,
      ),
    ]);
    announcements.addAll([
      Announcement(
        id: 'ann-1',
        title: 'A little earlier, a smoother morning',
        message:
            'Please be at your assigned stop five minutes before the scheduled pickup. Thank you for helping every journey begin on time.',
        audience: 'Whole school',
        time: _at(16, 0, day: -1),
      ),
      Announcement(
        id: 'ann-2',
        title: 'Examination week transport',
        message:
            'Afternoon trips will depart at 1:15 PM during examination week. The school will confirm the final dates with families.',
        audience: 'Whole school',
        time: _at(11, 30, day: -2),
      ),
    ]);
    notifications.add(
      AppNotification(
        id: 'notif-1',
        title: 'Your transport is ready',
        message:
            'Today’s routes and assigned vehicles are available. All information in this workspace is fictional demo data.',
        time: _at(6, 45),
      ),
    );
    documents.addAll([
      VehicleDocument(
        id: 'doc-1',
        vehicleId: 'bus-1',
        name: 'Registration certificate',
        number: 'DEMO-RC-4821',
        expiry: today.add(const Duration(days: 600)),
        status: 'Verified',
        asset: 'assets/registration.png',
      ),
      VehicleDocument(
        id: 'doc-2',
        vehicleId: 'bus-1',
        name: 'Insurance',
        number: 'DEMO-INS-4821',
        expiry: today.add(const Duration(days: 24)),
        status: 'Verified',
        asset: 'assets/insurance.png',
      ),
      VehicleDocument(
        id: 'doc-3',
        vehicleId: 'bus-1',
        name: 'Fitness certificate',
        number: 'DEMO-FIT-4821',
        expiry: today.add(const Duration(days: 180)),
        status: 'Verified',
        asset: 'assets/fitness.png',
      ),
      VehicleDocument(
        id: 'doc-4',
        vehicleId: 'bus-2',
        name: 'Insurance',
        number: 'DEMO-INS-4823',
        expiry: today.add(const Duration(days: 240)),
        status: 'Verified',
        asset: 'assets/insurance.png',
      ),
      VehicleDocument(
        id: 'doc-6',
        vehicleId: 'bus-2',
        name: 'Registration certificate',
        number: 'DEMO-RC-4823',
        expiry: today.add(const Duration(days: 600)),
        status: 'Verified',
        asset: 'assets/registration.png',
      ),
      VehicleDocument(
        id: 'doc-7',
        vehicleId: 'bus-2',
        name: 'Fitness certificate',
        number: 'DEMO-FIT-4823',
        expiry: today.add(const Duration(days: 180)),
        status: 'Verified',
        asset: 'assets/fitness.png',
      ),
      VehicleDocument(
        id: 'doc-8',
        vehicleId: 'bus-3',
        name: 'Registration certificate',
        number: 'DEMO-RC-4825',
        expiry: today.add(const Duration(days: 600)),
        status: 'Verified',
        asset: 'assets/registration.png',
      ),
      VehicleDocument(
        id: 'doc-9',
        vehicleId: 'bus-3',
        name: 'Fitness certificate',
        number: 'DEMO-FIT-4825',
        expiry: today.add(const Duration(days: 180)),
        status: 'Verified',
        asset: 'assets/fitness.png',
      ),
      VehicleDocument(
        id: 'doc-5',
        vehicleId: 'bus-3',
        name: 'Insurance',
        number: 'DEMO-FIT-4825',
        expiry: today.subtract(const Duration(days: 3)),
        status: 'Expired',
        asset: 'assets/fitness.png',
      ),
    ]);
    maintenance.addAll([
      MaintenanceRecord(
        id: 'mnt-1',
        vehicleId: 'bus-3',
        title: 'Brake inspection & repair',
        date: today.subtract(const Duration(days: 1)),
        type: 'Repair',
        description:
            'Front brake wear reported. Vehicle restricted pending service and compliance renewal.',
        cost: 6800,
      ),
      MaintenanceRecord(
        id: 'mnt-2',
        vehicleId: 'bus-1',
        title: 'Scheduled general service',
        date: today.add(const Duration(days: 3)),
        type: 'Service',
        description: 'Oil, filters and safety check.',
        cost: 4500,
      ),
      MaintenanceRecord(
        id: 'mnt-3',
        vehicleId: 'bus-2',
        title: 'Fuel refill',
        date: today.subtract(const Duration(days: 1)),
        type: 'Fuel',
        description: '35 litres diesel · odometer 31,600 km',
        cost: 3290,
        complete: true,
      ),
    ]);
    _audit('Demo workspace loaded', 'Fictional school, vehicles and people');
  }

  Vehicle vehicle(String id) => vehicles.firstWhere((v) => v.id == id);
  StaffMember member(String id) => staff.firstWhere((v) => v.id == id);
  SchoolRoute route(String id) => routes.firstWhere((v) => v.id == id);
  DemoTrip trip(String id) => trips.firstWhere((v) => v.id == id);
  LinkedChild get selectedChild => approvedChildren.firstWhere(
    (c) => c.id == selectedChildId,
    orElse: () => approvedChildren.first,
  );
  List<DemoTrip> get ownTrips => trips
      .where(
        (t) => role == UserRole.parent
            ? approvedChildren.any((c) => c.routeId == t.routeId)
            : role == UserRole.driver
            ? t.driverId == currentStaffId
            : role == UserRole.attendant
            ? t.attendantId == currentStaffId
            : true,
      )
      .toList();
  List<AppNotification> get visibleNotifications => notifications
      .where(
        (n) =>
            role != UserRole.parent ||
            n.routeId == null ||
            approvedChildren.any((c) => c.routeId == n.routeId),
      )
      .toList();
  int get unreadCount => visibleNotifications.where((n) => !n.read).length;
  void signIn(UserRole value, {String? accountId}) {
    if (serverMode) return;
    role = value;
    if (value == UserRole.schoolAdmin) {
      selectedAdminId = accountId ?? 'admin-1';
      if (!schoolAdministrators.any(
        (a) => a.id == selectedAdminId && a.active,
      )) {
        role = null;
      }
    }
    if (value == UserRole.fleetManager) {
      selectedManagerId = accountId ?? 'manager-1';
    }
    if (value == UserRole.driver || value == UserRole.attendant) {
      selectedStaffId =
          accountId ?? (value == UserRole.driver ? 'driver-1' : 'attendant-1');
    }
    if ([
      UserRole.driver,
      UserRole.attendant,
      UserRole.fleetManager,
    ].contains(value)) {
      final id = value == UserRole.fleetManager
          ? selectedManagerId
          : selectedStaffId;
      if (!staff.any(
        (s) => s.id == id && s.role == value && s.contactVerified,
      )) {
        role = null;
      }
    }
    if (value == UserRole.parent) {
      selectedParentId = accountId ?? 'parent-1';
      if (approvedChildren.isEmpty) {
        role = null;
      } else {
        selectedChildId = approvedChildren.first.id;
      }
    }
    if (role != null) {
      final read = _demoNotificationReads[this.accountId] ?? const <String>{};
      for (final n in notifications) {
        n.read = read.contains(n.id);
      }
    }
    notifyListeners();
  }

  void signOut() {
    if (serverMode) {
      unawaited(disconnect());
      return;
    }
    role = null;
    notifyListeners();
  }

  void setSelectedChild(String id) {
    if (approvedChildren.any((c) => c.id == id)) {
      selectedChildId = id;
      notifyListeners();
    }
  }

  void setDarkMode(bool value) {
    if (serverMode) {
      unawaited(api!.writePreference('darkMode', value.toString()));
    }
    darkMode = value;
    notifyListeners();
  }

  void setConnected(bool value) {
    if (serverMode) return;
    connected = value;
    if (value) {
      for (final t in trips.where((t) => t.tracking)) {
        if (bufferedLocations(t.id) > 0) {
          _progress[t.id] =
              (routeProgress(t.id) + bufferedLocations(t.id) * .025).clamp(
                0,
                .95,
              );
          _locationTimes[t.id] = today;
          _buffered[t.id] = 0;
        }
      }
    }
    _audit('Demo connection changed', value ? 'Online' : 'Offline');
    notifyListeners();
  }

  void setNotifications(bool value) {
    if (serverMode) {
      unawaited(api!.writePreference('notifications', value.toString()));
    }
    notificationsEnabled = value;
    notifyListeners();
  }

  void setLanguage(String value) {
    if (serverMode) unawaited(api!.writePreference('language', value));
    language = value;
    notifyListeners();
  }

  void markNotificationRead(String id) {
    if (serverMode) {
      unawaited(remoteCommand('notification.read', {'id': id}));
      return;
    }
    notifications.firstWhere((n) => n.id == id).read = true;
    if (role != null) (_demoNotificationReads[accountId] ??= {}).add(id);
    notifyListeners();
  }

  void markAllRead() {
    if (serverMode) {
      unawaited(remoteCommand('notification.readAll', {}));
      return;
    }
    for (final n in visibleNotifications) {
      n.read = true;
      if (role != null) (_demoNotificationReads[accountId] ??= {}).add(n.id);
    }
    notifyListeners();
  }

  String? assignmentError(DemoTrip t, {bool requirePresence = false}) {
    if (!vehicle(t.vehicleId).eligible) {
      return 'This vehicle is restricted or awaiting school approval.';
    }
    for (final name in mandatoryDocumentTypes) {
      if (!documents.any(
        (d) =>
            d.vehicleId == t.vehicleId &&
            d.name == name &&
            d.status == 'Verified' &&
            !d.expiry.isBefore(today),
      )) {
        return 'Required document missing, expired or awaiting verification: $name.';
      }
    }
    if (!member(t.driverId).eligible || !member(t.attendantId).eligible) {
      return 'Both staff members must be verified and eligible.';
    }
    for (final other in trips) {
      if (other.id == t.id || other.finished) continue;
      final overlaps =
          t.startTime.isBefore(other.endTime) &&
          t.endTime.isAfter(other.startTime);
      final shared =
          t.vehicleId == other.vehicleId ||
          t.driverId == other.driverId ||
          t.attendantId == other.attendantId;
      if (shared && overlaps) {
        return 'Vehicle or staff assignment overlaps ${other.id}.';
      }
      if (shared && other.tracking && t.tracking) {
        return 'A staff member or vehicle already has an active trip.';
      }
    }
    if (requirePresence && (!t.driverConfirmed || !t.attendantConfirmed)) {
      return 'Driver and attendant must independently confirm presence.';
    }
    return null;
  }

  bool _owns(DemoTrip t, UserRole actor) =>
      role == actor &&
      ((actor == UserRole.driver && t.driverId == currentStaffId) ||
          (actor == UserRole.attendant && t.attendantId == currentStaffId));
  FutureOr<String?> confirmPresence(String id, UserRole actor) {
    if (serverMode) {
      return remoteCommand('trip.presence', {'id': id});
    }
    final t = trip(id);
    if (!_owns(t, actor)) {
      return 'Only the assigned staff member can confirm their own presence.';
    }
    if (!connected) {
      return 'An online connection is required to confirm presence.';
    }
    if (t.status != TripStatus.scheduled && t.status != TripStatus.ready) {
      return 'Presence confirmation is closed for this trip.';
    }
    final error = assignmentError(t);
    if (error != null) return error;
    if (actor == UserRole.driver) {
      t.driverConfirmed = true;
    } else {
      t.attendantConfirmed = true;
    }
    if (t.driverConfirmed && t.attendantConfirmed) t.status = TripStatus.ready;
    _audit('Presence confirmed', '${actor.label} · $id');
    notifyListeners();
    return null;
  }

  FutureOr<String?> startTrip(String id) {
    if (serverMode) {
      return remoteStartTrip(id);
    }
    final t = trip(id);
    if (!_owns(t, UserRole.driver)) {
      return 'Only the assigned driver can start this trip.';
    }
    if (!connected) return 'An online connection is required to start a trip.';
    if (t.status != TripStatus.ready) {
      return 'Both staff confirmations are required before starting.';
    }
    final error = assignmentError(t, requirePresence: true);
    if (error != null) return error;
    if (trips.any(
      (o) =>
          o.id != id &&
          o.tracking &&
          (o.driverId == t.driverId ||
              o.attendantId == t.attendantId ||
              o.vehicleId == t.vehicleId),
    )) {
      return 'Assigned staff or vehicle already has an active trip.';
    }
    t.status = TripStatus.active;
    _notify(
      'Trip started',
      '${route(t.routeId).name} is on the way.',
      t.routeId,
    );
    _audit('Trip started', id);
    notifyListeners();
    return null;
  }

  FutureOr<String?> confirmCompletion(String id, UserRole actor) {
    if (serverMode) {
      return remoteCommand('trip.complete', {'id': id});
    }
    final t = trip(id);
    if (!_owns(t, actor)) {
      return 'Only the assigned staff member can confirm their own completion.';
    }
    if (!connected) {
      return 'An online connection is required to complete a trip.';
    }
    if (!t.tracking && t.status != TripStatus.completionPending) {
      return 'This trip is not active.';
    }
    if (actor == UserRole.driver) {
      t.driverCompletion = true;
    } else {
      t.attendantCompletion = true;
    }
    if (t.driverCompletion && t.attendantCompletion) {
      t.status = TripStatus.completed;
      _notify(
        'Trip completed',
        '${route(t.routeId).name} has completed safely.',
        t.routeId,
      );
    } else if (t.driverCompletion) {
      t.status = TripStatus.completionPending;
    }
    _audit('Completion confirmed', '${actor.label} · $id');
    notifyListeners();
    return null;
  }

  FutureOr<String?> reportIncident({
    required String tripId,
    required String type,
    required String description,
    int delayMinutes = 0,
  }) {
    if (serverMode) {
      return remoteCommand('incident.report', {
        'tripId': tripId,
        'type': type,
        'description': description,
        'delayMinutes': delayMinutes,
        'notifyParents': true,
      });
    }
    if (role == null || role == UserRole.parent) {
      return 'Only authorised staff may report incidents.';
    }
    final t = trip(tripId);
    if (!canManageFleet && !ownTrips.contains(t)) {
      return 'This trip is not assigned to you.';
    }
    if (t.finished) {
      return 'Completed and cancelled trip records are preserved.';
    }
    if (description.trim().isEmpty) return 'Enter a brief description.';
    incidents.insert(
      0,
      Incident(
        id: 'INC-${100 + incidents.length}',
        tripId: tripId,
        type: type,
        description: description.trim(),
        reporter: profileName,
        time: today,
      ),
    );
    t.operationalStatus = type;
    t.delayMinutes = delayMinutes;
    if ((type == 'Breakdown' || type == 'Trip interrupted') && t.tracking) {
      t.status = TripStatus.interrupted;
    }
    _notify(
      type,
      '${route(t.routeId).name}: ${description.trim()}${delayMinutes > 0 ? ' Estimated additional delay: $delayMinutes minutes.' : ''}',
      t.routeId,
    );
    _audit('Incident reported', '$tripId · $type');
    notifyListeners();
    return null;
  }

  FutureOr<String?> resolveIncident(String id, String resolution) {
    if (serverMode) {
      return remoteCommand('incident.resolve', {
        'id': id,
        'resolution': resolution,
      });
    }
    if (!canManageFleet) {
      return 'School Administrator or Fleet Manager access required.';
    }
    if (resolution.trim().isEmpty) return 'Record the resolution.';
    final i = incidents.firstWhere((i) => i.id == id);
    i.resolved = true;
    i.resolution = resolution.trim();
    final t = trip(i.tripId);
    if (!t.finished) t.operationalStatus = 'On schedule';
    // Incident resolution records coordination. Only eligible assigned staff can resume.
    if (t.status == TripStatus.interrupted &&
        assignmentError(t) == null &&
        t.driverConfirmed &&
        t.attendantConfirmed &&
        !t.driverCompletion &&
        !t.attendantCompletion) {
      t.status = TripStatus.active;
    }
    _notify('Incident update', resolution.trim(), t.routeId);
    _audit('Incident resolved', '$id · $resolution');
    notifyListeners();
    return null;
  }

  void addTripNote(String id, String note) {
    if (serverMode) {
      serverError =
          'Trip notes cannot be changed directly. Report an incident for an audited update.';
      notifyListeners();
      return;
    }
    if (note.trim().isEmpty || role == UserRole.parent || role == null) return;
    final t = trip(id);
    if (!canManageFleet && !ownTrips.contains(t)) return;
    t.notes.add('$profileName: ${note.trim()}');
    _audit('Trip note added', id);
    notifyListeners();
  }

  FutureOr<String?> saveTrip(DemoTrip value, {String? editingId}) {
    if (serverMode) {
      return remoteCommand('trip.save', {
        ...tripPayload(value),
        'editingId': ?editingId,
      });
    }
    if (!canManageFleet) {
      return 'School Administrator or Fleet Manager access required.';
    }
    if (!value.endTime.isAfter(value.startTime)) {
      return 'Arrival must follow departure.';
    }
    final error = assignmentError(value);
    if (error != null) return error;
    if (editingId != null) {
      final old = trip(editingId);
      if (old.finished ||
          old.tracking ||
          old.status == TripStatus.completionPending) {
        return 'Historical and active trips cannot be edited.';
      }
      trips[trips.indexOf(old)] = value;
    } else {
      trips.add(value);
    }
    _audit('Trip schedule saved', value.id);
    notifyListeners();
    return null;
  }

  FutureOr<String?> saveRecurringTrips(
    DemoTrip template,
    DateTime until,
    Set<int> weekdays,
  ) {
    if (serverMode) {
      return remoteCommand('trip.recurring', {
        ...tripPayload(template),
        'until': until.toIso8601String().split('T').first,
        'weekdays': weekdays.toList(),
      });
    }
    if (!canManageFleet) {
      return 'School Administrator or Fleet Manager access required.';
    }
    if (weekdays.isEmpty) return 'Choose at least one weekday.';
    final first = DateTime(
      template.startTime.year,
      template.startTime.month,
      template.startTime.day,
    );
    final last = DateTime(until.year, until.month, until.day);
    if (last.isBefore(first) || last.difference(first).inDays > 31) {
      return 'Choose an end date within 31 days of the start.';
    }
    if (!template.endTime.isAfter(template.startTime)) {
      return 'Arrival must follow departure.';
    }
    final pending = <DemoTrip>[];
    for (
      var date = first;
      !date.isAfter(last);
      date = date.add(const Duration(days: 1))
    ) {
      if (!weekdays.contains(date.weekday)) continue;
      final offset = date.difference(first);
      final value = DemoTrip(
        id: '${template.id}-${date.month}${date.day}',
        routeId: template.routeId,
        vehicleId: template.vehicleId,
        driverId: template.driverId,
        attendantId: template.attendantId,
        title: template.title,
        startTime: template.startTime.add(offset),
        endTime: template.endTime.add(offset),
        recurring: true,
      );
      final error = assignmentError(value);
      if (error != null) return error;
      pending.add(value);
    }
    if (pending.isEmpty) {
      return 'The selected date range contains no selected weekdays.';
    }
    trips.addAll(pending);
    _audit('Recurring schedule created', '${pending.length} individual trips');
    notifyListeners();
    return null;
  }

  FutureOr<String?> cancelTrip(String id) {
    if (serverMode) {
      return remoteCommand('trip.cancel', {'id': id});
    }
    if (!canManageFleet) {
      return 'School Administrator or Fleet Manager access required.';
    }
    final t = trip(id);
    if (t.finished || t.tracking || t.status == TripStatus.completionPending) {
      return 'Only upcoming trips can be cancelled.';
    }
    t.status = TripStatus.cancelled;
    _notify(
      'Trip cancelled',
      '${t.title} on ${route(t.routeId).name} has been cancelled.',
      t.routeId,
    );
    _audit('Trip cancelled', id);
    notifyListeners();
    return null;
  }

  Future<void> addMaintenance(MaintenanceRecord record) async {
    if (serverMode) {
      return remoteVoid('maintenance.save', {
        'vehicleId': record.vehicleId,
        'title': record.title,
        'date': record.date.toIso8601String(),
        'type': record.type,
        'description': record.description,
        'cost': record.cost,
      });
    }
    if (role != UserRole.fleetManager || !isStaffWorkspaceEligible) return;
    maintenance.insert(0, record);
    _audit('Fleet record added', record.title);
    notifyListeners();
  }

  Future<void> completeMaintenance(String id) async {
    if (serverMode) return remoteVoid('maintenance.complete', {'id': id});
    if (role != UserRole.fleetManager || !isStaffWorkspaceEligible) return;
    maintenance.firstWhere((m) => m.id == id).complete = true;
    _audit('Maintenance completed', id);
    notifyListeners();
  }

  Future<void> renewDocument(String id) async {
    if (serverMode) {
      return remoteVoid('vehicle.document.renew', {
        'id': id,
        'demoAsset': persistentDemo,
      });
    }
    if (!canManageFleet) return;
    final d = documents.firstWhere((d) => d.id == id);
    d.status = 'Under Review';
    d.expiry = today.add(const Duration(days: 365));
    _audit('Document renewal submitted', id);
    notifyListeners();
  }

  FutureOr<String?> recordOdometer(String id, int reading) {
    if (serverMode) {
      return remoteCommand('odometer.record', {
        'vehicleId': id,
        'reading': reading,
      });
    }
    if (!isStaffWorkspaceEligible ||
        (role != UserRole.fleetManager && role != UserRole.driver)) {
      return 'Access denied.';
    }
    final v = vehicle(id);
    if (role == UserRole.driver &&
        !member(currentStaffId).vehicleIds.contains(id)) {
      return 'This vehicle is not assigned to you.';
    }
    if (reading < v.odometer) return 'Odometer cannot decrease.';
    v.odometer = reading;
    maintenance.insert(
      0,
      MaintenanceRecord(
        id: 'odo-${maintenance.length}',
        vehicleId: id,
        title: 'Odometer reading',
        date: today,
        type: 'Odometer',
        description: 'Manually recorded: $reading km',
        cost: 0,
        complete: true,
      ),
    );
    _audit('Odometer recorded', '$id · $reading km');
    notifyListeners();
    return null;
  }

  FutureOr<String?> recordFuel(
    String vehicleId, {
    required double litres,
    required double cost,
    required int odometer,
  }) {
    if (serverMode) {
      return remoteCommand('fuel.record', {
        'vehicleId': vehicleId,
        'litres': litres,
        'cost': cost,
        'odometer': odometer,
      });
    }
    if (!isStaffWorkspaceEligible ||
        (role != UserRole.fleetManager && role != UserRole.driver)) {
      return 'Access denied.';
    }
    if (litres <= 0 || cost < 0) {
      return 'Enter a positive fuel quantity and valid cost.';
    }
    final error = recordOdometer(vehicleId, odometer) as String?;
    if (error != null) return error;
    maintenance.insert(
      0,
      MaintenanceRecord(
        id: 'fuel-${maintenance.length}',
        vehicleId: vehicleId,
        title: 'Fuel refill',
        date: today,
        type: 'Fuel',
        description: '$litres litres · ₹$cost · $odometer km',
        cost: cost,
        complete: true,
      ),
    );
    notifyListeners();
    return null;
  }

  FutureOr<String?> recordInspection(
    String vehicleId, {
    required String details,
    required bool passed,
  }) {
    if (serverMode) {
      return remoteCommand('inspection.record', {
        'vehicleId': vehicleId,
        'details': details,
        'passed': passed,
      });
    }
    if (!isStaffWorkspaceEligible ||
        (role != UserRole.fleetManager && role != UserRole.driver)) {
      return 'Access denied.';
    }
    if (role == UserRole.driver &&
        !member(currentStaffId).vehicleIds.contains(vehicleId)) {
      return 'This vehicle is not assigned to you.';
    }
    if (details.trim().isEmpty) return 'Record the inspection findings.';
    maintenance.insert(
      0,
      MaintenanceRecord(
        id: 'inspect-${maintenance.length}',
        vehicleId: vehicleId,
        title: passed ? 'Inspection passed' : 'Inspection: defect reported',
        date: today,
        type: 'Inspection',
        description: details.trim(),
        cost: 0,
        complete: passed,
      ),
    );
    if (!passed) vehicle(vehicleId).status = 'Restricted';
    _audit('Vehicle inspection', details);
    notifyListeners();
    return null;
  }

  @override
  void dispose() {
    _offlineDisposed = true;
    unawaited(closeOfflineDemo());
    _workspacePoll?.cancel();
    gps?.dispose();
    api?.dispose();
    super.dispose();
  }

  void _notify(String title, String message, String routeId) {
    notifications.insert(
      0,
      AppNotification(
        id: 'notif-${notifications.length + 1}',
        title: title,
        message: message,
        time: today,
        routeId: routeId,
      ),
    );
  }

  void _audit(String action, String detail) {
    audit.add(
      AuditEntry(
        action,
        detail,
        today,
        role == null ? 'Demo system' : profileName,
      ),
    );
  }

  void resetDemo() {
    if (serverMode) return;
    role = null;
    connected = true;
    _passwords.clear();
    _demoNotificationReads.clear();
    offlineRecoveryNotice = null;
    _invitations.clear();
    _invitationSequence = 0;
    _locationTimes.clear();
    _buffered.clear();
    _progress.clear();
    vehicles.clear();
    staff.clear();
    routes.clear();
    trips.clear();
    children.clear();
    incidents.clear();
    announcements.clear();
    notifications.clear();
    documents.clear();
    maintenance.clear();
    audit.clear();
    _seed();
    seedAdministration();
    notifyListeners();
  }
}
