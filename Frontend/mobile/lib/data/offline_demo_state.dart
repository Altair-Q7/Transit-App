part of 'app_state.dart';

/// Explicit versioned snapshots keep local demonstration data independent from
/// server DTOs. No current session/role is restored: cold starts require login.
extension OfflineDemoState on AppState {
  Map<String, dynamic> _demoSnapshot() => {
    'schemaVersion': 1,
    'clock': today.toIso8601String(),
    'schoolName': schoolName,
    'schoolId': schoolId,
    'preferences': {
      'darkMode': darkMode,
      'notifications': notificationsEnabled,
      'language': language,
      'simulatedConnection': connected,
    },
    'passwords': _passwords,
    'invitationSequence': _invitationSequence,
    'invitations': _invitations.values
        .map(
          (v) => {
            'accountId': v.accountId,
            'email': v.email,
            'code': v.code,
            'expiresAt': v.expiresAt.toIso8601String(),
            'accepted': v.accepted,
          },
        )
        .toList(),
    'staffEmails': staffEmails,
    'mandatoryDocuments': mandatoryDocumentTypes,
    'vehicles': vehicles
        .map(
          (v) => {
            'id': v.id,
            'registration': v.registration,
            'name': v.name,
            'model': v.model,
            'seats': v.seats,
            'status': v.status,
            'odometer': v.odometer,
            'fuelPercent': v.fuelPercent,
            'approved': v.approved,
          },
        )
        .toList(),
    'staff': staff
        .map(
          (v) => {
            'id': v.id,
            'name': v.name,
            'role': v.role.name,
            'phone': v.phone,
            'status': v.status,
            'licence': v.licence,
            'vehicleIds': v.vehicleIds,
            'contactVerified': v.contactVerified,
            'licenceExpiry': v.licenceExpiry?.toIso8601String(),
            'identityDocument': v.identityDocument,
          },
        )
        .toList(),
    'routes': routes.map(_demoRoute).toList(),
    'routeHistory': routeHistory.map(
      (key, value) => MapEntry(key, _demoRoute(value)),
    ),
    'trips': trips
        .map(
          (v) => {
            'id': v.id,
            'routeId': v.routeId,
            'vehicleId': v.vehicleId,
            'driverId': v.driverId,
            'attendantId': v.attendantId,
            'title': v.title,
            'startTime': v.startTime.toIso8601String(),
            'endTime': v.endTime.toIso8601String(),
            'status': v.status.name,
            'driverConfirmed': v.driverConfirmed,
            'attendantConfirmed': v.attendantConfirmed,
            'driverCompletion': v.driverCompletion,
            'attendantCompletion': v.attendantCompletion,
            'recurring': v.recurring,
            'operationalStatus': v.operationalStatus,
            'delayMinutes': v.delayMinutes,
            'notes': v.notes,
          },
        )
        .toList(),
    'children': children
        .map(
          (v) => {
            'id': v.id,
            'name': v.name,
            'className': v.className,
            'admissionNumber': v.admissionNumber,
            'routeId': v.routeId,
            'stop': v.stop,
            'initials': v.initials,
            'approved': v.approved,
          },
        )
        .toList(),
    'guardians': guardians
        .map(
          (v) => {
            'id': v.id,
            'name': v.name,
            'email': v.email,
            'phone': v.phone,
            'childIds': v.childIds.toList(),
            'approvedChildIds': v.approvedChildIds.toList(),
            'contactVerified': v.contactVerified,
          },
        )
        .toList(),
    'administrators': schoolAdministrators
        .map(
          (v) => {
            'id': v.id,
            'name': v.name,
            'email': v.email,
            'active': v.active,
            'primary': v.primary,
            'contactVerified': v.contactVerified,
          },
        )
        .toList(),
    'drafts': vehicleDrafts.values
        .map(
          (v) => {
            'id': v.id,
            'registration': v.registration,
            'manufacturer': v.manufacturer,
            'model': v.model,
            'year': v.year,
            'capacity': v.capacity,
            'chassis': v.chassis,
            'engine': v.engine,
            'ownership': v.ownership,
            'driverId': v.driverId,
            'attendantId': v.attendantId,
            'photo': v.photo,
            'stage': v.stage,
          },
        )
        .toList(),
    'incidents': incidents
        .map(
          (v) => {
            'id': v.id,
            'tripId': v.tripId,
            'type': v.type,
            'description': v.description,
            'reporter': v.reporter,
            'time': v.time.toIso8601String(),
            'resolved': v.resolved,
            'resolution': v.resolution,
          },
        )
        .toList(),
    'announcements': announcements
        .map(
          (v) => {
            'id': v.id,
            'title': v.title,
            'message': v.message,
            'audience': v.audience,
            'time': v.time.toIso8601String(),
            'status': v.status,
            'routeId': v.routeId,
          },
        )
        .toList(),
    'notifications': notifications
        .map(
          (v) => {
            'id': v.id,
            'title': v.title,
            'message': v.message,
            'time': v.time.toIso8601String(),
            'routeId': v.routeId,
          },
        )
        .toList(),
    'notificationReads': _demoNotificationReads.map(
      (k, v) => MapEntry(k, v.toList()),
    ),
    'documents': documents
        .map(
          (v) => {
            'id': v.id,
            'vehicleId': v.vehicleId,
            'name': v.name,
            'number': v.number,
            'expiry': v.expiry.toIso8601String(),
            'status': v.status,
            'asset': v.asset,
          },
        )
        .toList(),
    'maintenance': maintenance
        .map(
          (v) => {
            'id': v.id,
            'vehicleId': v.vehicleId,
            'title': v.title,
            'date': v.date.toIso8601String(),
            'type': v.type,
            'description': v.description,
            'cost': v.cost,
            'complete': v.complete,
          },
        )
        .toList(),
    'audit': audit
        .map(
          (v) => {
            'action': v.action,
            'detail': v.detail,
            'time': v.time.toIso8601String(),
            'actor': v.actor,
          },
        )
        .toList(),
    'locationTimes': _locationTimes.map(
      (key, value) => MapEntry(key, value.toIso8601String()),
    ),
    'buffered': _buffered,
    'progress': _progress,
  };

  void _restoreDemoSnapshot(Map<String, dynamic> data) {
    if (data['schemaVersion'] != 1) {
      throw const FormatException('Unsupported demo data version.');
    }
    // Decode before replacing any collection, so malformed data never produces
    // a half-restored school. A caller retains the unreadable original in SQLite.
    final decodedVehicles = _demoRows(data, 'vehicles')
        .map(
          (v) => Vehicle(
            id: v['id'],
            registration: v['registration'],
            name: v['name'],
            model: v['model'],
            seats: v['seats'],
            status: v['status'],
            odometer: v['odometer'],
            fuelPercent: v['fuelPercent'],
            approved: v['approved'],
          ),
        )
        .toList();
    final decodedStaff = _demoRows(data, 'staff').map((v) {
      final person = StaffMember(
        id: v['id'],
        name: v['name'],
        role: UserRole.values.byName(v['role']),
        phone: v['phone'],
        status: v['status'],
        licence: v['licence'],
        vehicleIds: List<String>.from(v['vehicleIds']),
        contactVerified: v['contactVerified'],
      );
      person.licenceExpiry = v['licenceExpiry'] == null
          ? null
          : DateTime.parse(v['licenceExpiry']);
      person.identityDocument = v['identityDocument'];
      return person;
    }).toList();
    final decodedRoutes = _demoRows(
      data,
      'routes',
    ).map(_demoReadRoute).toList();
    final decodedTrips = _demoRows(data, 'trips')
        .map(
          (v) => DemoTrip(
            id: v['id'],
            routeId: v['routeId'],
            vehicleId: v['vehicleId'],
            driverId: v['driverId'],
            attendantId: v['attendantId'],
            title: v['title'],
            startTime: DateTime.parse(v['startTime']),
            endTime: DateTime.parse(v['endTime']),
            status: TripStatus.values.byName(v['status']),
            driverConfirmed: v['driverConfirmed'],
            attendantConfirmed: v['attendantConfirmed'],
            driverCompletion: v['driverCompletion'],
            attendantCompletion: v['attendantCompletion'],
            operationalStatus: v['operationalStatus'],
            delayMinutes: v['delayMinutes'],
            recurring: v['recurring'],
            notes: List<String>.from(v['notes']),
          ),
        )
        .toList();
    final decodedChildren = _demoRows(data, 'children')
        .map(
          (v) => LinkedChild(
            id: v['id'],
            name: v['name'],
            className: v['className'],
            admissionNumber: v['admissionNumber'],
            routeId: v['routeId'],
            stop: v['stop'],
            initials: v['initials'],
            approved: v['approved'],
          ),
        )
        .toList();
    final decodedGuardians = _demoRows(data, 'guardians')
        .map(
          (v) => GuardianAccount(
            id: v['id'],
            name: v['name'],
            email: v['email'],
            phone: v['phone'],
            childIds: Set<String>.from(v['childIds']),
            approvedChildIds: Set<String>.from(v['approvedChildIds']),
            contactVerified: v['contactVerified'],
          ),
        )
        .toList();
    final decodedAdmins = _demoRows(data, 'administrators')
        .map(
          (v) => SchoolAdministrator(
            id: v['id'],
            name: v['name'],
            email: v['email'],
            active: v['active'],
            primary: v['primary'],
            contactVerified: v['contactVerified'],
          ),
        )
        .toList();
    final decodedDrafts = _demoRows(data, 'drafts')
        .map(
          (v) => VehicleDraft(
            id: v['id'],
            registration: v['registration'],
            manufacturer: v['manufacturer'],
            model: v['model'],
            year: v['year'],
            capacity: v['capacity'],
            chassis: v['chassis'],
            engine: v['engine'],
            ownership: v['ownership'],
            driverId: v['driverId'],
            attendantId: v['attendantId'],
            photo: v['photo'],
            stage: v['stage'],
          ),
        )
        .toList();
    final decodedIncidents = _demoRows(data, 'incidents')
        .map(
          (v) => Incident(
            id: v['id'],
            tripId: v['tripId'],
            type: v['type'],
            description: v['description'],
            reporter: v['reporter'],
            time: DateTime.parse(v['time']),
            resolved: v['resolved'],
            resolution: v['resolution'],
          ),
        )
        .toList();
    final decodedAnnouncements = _demoRows(data, 'announcements')
        .map(
          (v) => Announcement(
            id: v['id'],
            title: v['title'],
            message: v['message'],
            audience: v['audience'],
            time: DateTime.parse(v['time']),
            status: v['status'],
            routeId: v['routeId'],
          ),
        )
        .toList();
    final decodedNotifications = _demoRows(data, 'notifications')
        .map(
          (v) => AppNotification(
            id: v['id'],
            title: v['title'],
            message: v['message'],
            time: DateTime.parse(v['time']),
            routeId: v['routeId'],
          ),
        )
        .toList();
    final decodedDocuments = _demoRows(data, 'documents')
        .map(
          (v) => VehicleDocument(
            id: v['id'],
            vehicleId: v['vehicleId'],
            name: v['name'],
            number: v['number'],
            expiry: DateTime.parse(v['expiry']),
            status: v['status'],
            asset: v['asset'],
          ),
        )
        .toList();
    final decodedMaintenance = _demoRows(data, 'maintenance')
        .map(
          (v) => MaintenanceRecord(
            id: v['id'],
            vehicleId: v['vehicleId'],
            title: v['title'],
            date: DateTime.parse(v['date']),
            type: v['type'],
            description: v['description'],
            cost: (v['cost'] as num).toDouble(),
            complete: v['complete'],
          ),
        )
        .toList();
    final decodedAudit = _demoRows(data, 'audit')
        .map(
          (v) => AuditEntry(
            v['action'],
            v['detail'],
            DateTime.parse(v['time']),
            v['actor'],
          ),
        )
        .toList();
    final reads = (data['notificationReads'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, Set<String>.from(v)),
    );
    final invitations = _demoRows(data, 'invitations').map((v) {
      final invitation = DemoInvitation(
        accountId: v['accountId'],
        email: v['email'],
        code: v['code'],
        expiresAt: DateTime.parse(v['expiresAt']),
      );
      invitation.accepted = v['accepted'];
      return invitation;
    }).toList();
    final history = (data['routeHistory'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, _demoReadRoute(Map<String, dynamic>.from(v))),
    );
    final passwords = Map<String, String>.from(data['passwords']);
    final emails = Map<String, String>.from(data['staffEmails']);
    final required = List<String>.from(data['mandatoryDocuments']);
    final locations = (data['locationTimes'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, DateTime.parse(v)),
    );
    final buffered = Map<String, int>.from(data['buffered']);
    final progress = (data['progress'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, (v as num).toDouble()),
    );
    final prefs = data['preferences'] as Map<String, dynamic>;
    final name = data['schoolName'] as String;
    final id = data['schoolId'] as String;
    final sequence = data['invitationSequence'] as int;
    final dark = prefs['darkMode'] as bool;
    final alerts = prefs['notifications'] as bool;
    final lang = prefs['language'] as String;
    final connection = prefs['simulatedConnection'] as bool;
    if (decodedVehicles.isEmpty ||
        decodedRoutes.isEmpty ||
        !decodedAdmins.any((a) => a.active && a.contactVerified)) {
      throw const FormatException('Demo school is incomplete.');
    }
    final vehicleIds = decodedVehicles.map((v) => v.id).toSet();
    final staffIds = decodedStaff.map((v) => v.id).toSet();
    final routeIds = decodedRoutes.map((v) => v.id).toSet();
    if (decodedTrips.any(
          (t) =>
              !vehicleIds.contains(t.vehicleId) ||
              !staffIds.contains(t.driverId) ||
              !staffIds.contains(t.attendantId) ||
              !routeIds.contains(t.routeId),
        ) ||
        decodedChildren.any((c) => !routeIds.contains(c.routeId))) {
      throw const FormatException('Demo relationships are incomplete.');
    }
    vehicles
      ..clear()
      ..addAll(decodedVehicles);
    staff
      ..clear()
      ..addAll(decodedStaff);
    routes
      ..clear()
      ..addAll(decodedRoutes);
    trips
      ..clear()
      ..addAll(decodedTrips);
    children
      ..clear()
      ..addAll(decodedChildren);
    guardians
      ..clear()
      ..addAll(decodedGuardians);
    schoolAdministrators
      ..clear()
      ..addAll(decodedAdmins);
    vehicleDrafts
      ..clear()
      ..addEntries(decodedDrafts.map((v) => MapEntry(v.id, v)));
    incidents
      ..clear()
      ..addAll(decodedIncidents);
    announcements
      ..clear()
      ..addAll(decodedAnnouncements);
    notifications
      ..clear()
      ..addAll(decodedNotifications);
    documents
      ..clear()
      ..addAll(decodedDocuments);
    maintenance
      ..clear()
      ..addAll(decodedMaintenance);
    audit
      ..clear()
      ..addAll(decodedAudit);
    _demoNotificationReads
      ..clear()
      ..addAll(reads);
    _invitations
      ..clear()
      ..addEntries(invitations.map((v) => MapEntry(v.accountId, v)));
    routeHistory
      ..clear()
      ..addAll(history);
    _passwords
      ..clear()
      ..addAll(passwords);
    staffEmails
      ..clear()
      ..addAll(emails);
    mandatoryDocumentTypes
      ..clear()
      ..addAll(required);
    _locationTimes
      ..clear()
      ..addAll(locations);
    _buffered
      ..clear()
      ..addAll(buffered);
    _progress
      ..clear()
      ..addAll(progress);
    schoolName = name;
    schoolId = id;
    _invitationSequence = sequence;
    darkMode = dark;
    notificationsEnabled = alerts;
    language = lang;
    connected = connection;
  }
}

List<Map<String, dynamic>> _demoRows(Map<String, dynamic> data, String key) =>
    (data[key] as List).map((v) => Map<String, dynamic>.from(v)).toList();

Map<String, dynamic> _demoRoute(SchoolRoute v) => {
  'id': v.id,
  'code': v.code,
  'name': v.name,
  'distance': v.distance,
  'geometry': v.geometry,
  'stops': v.stops
      .map(
        (s) => {
          'name': s.name,
          'time': s.time,
          'latitude': s.latitude,
          'longitude': s.longitude,
        },
      )
      .toList(),
};

SchoolRoute _demoReadRoute(Map<String, dynamic> v) => SchoolRoute(
  id: v['id'],
  code: v['code'],
  name: v['name'],
  distance: v['distance'],
  geometry: v['geometry'] == null
      ? null
      : Map<String, dynamic>.from(v['geometry']),
  stops: (v['stops'] as List)
      .map(
        (s) => RouteStop(
          s['name'],
          s['time'],
          latitude: (s['latitude'] as num?)?.toDouble(),
          longitude: (s['longitude'] as num?)?.toDouble(),
        ),
      )
      .toList(),
);
