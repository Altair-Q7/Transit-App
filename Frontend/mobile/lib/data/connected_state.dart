part of 'app_state.dart';

/// Server snapshots are authoritative. The in-memory preview is never a save
/// fallback: a failed request keeps the prior server snapshot and returns error.
extension ConnectedState on AppState {
  Future<void> initialiseConnection() async {
    if (!serverMode) return;
    restoringSession = true;
    _changed();
    try {
      darkMode = await api!.readPreference('darkMode') == 'true';
      notificationsEnabled =
          await api!.readPreference('notifications') != 'false';
      language = await api!.readPreference('language') ?? 'English';
      if (await api!.restore()) await refreshWorkspace();
    } catch (e) {
      serverError = e.toString();
    }
    restoringSession = false;
    _changed();
  }

  Future<Map<String, dynamic>> loginServer(
    String contact,
    String password,
  ) async {
    final response = await api!.request('POST', '/auth/login', {
      'contact': contact.trim(),
      'password': password,
    });
    if (response['mfaRequired'] != true) await _acceptSession(response);
    return response;
  }

  Future<void> verifyServer(String challengeId, String code) async {
    await _acceptSession(
      await api!.request('POST', '/auth/verify', {
        'challengeId': challengeId,
        'code': code,
      }),
    );
  }

  Future<void> _acceptSession(Map<String, dynamic> response) async {
    if ((response['user'] as Map?)?['role'] == 'superAdmin') {
      throw const ApiFailure(
        'Platform Super Administrator access is available in the web application. Use your school account here.',
      );
    }
    await api!.saveSession(response);
    await refreshWorkspace();
    if (role == null && serverError != null) throw ApiFailure(serverError!);
    _workspacePoll?.cancel();
    _workspacePoll = Timer.periodic(const Duration(seconds: 12), (_) {
      if (role != null && !serverBusy && appForeground) {
        unawaited(refreshWorkspace());
      }
    });
  }

  Future<void> refreshWorkspace() async {
    if (!serverMode || _refreshingWorkspace || serverBusy) return;
    _refreshingWorkspace = true;
    try {
      final value = await api!.request('GET', '/workspace');
      applyWorkspace(value);
      connected = true;
      serverError = null;
      _workspacePoll ??= Timer.periodic(const Duration(seconds: 12), (_) {
        if (role != null && !serverBusy && appForeground) {
          unawaited(refreshWorkspace());
        }
      });
    } catch (e) {
      connected = false;
      serverError = e.toString();
      if (e is ApiFailure && e.status == 401) {
        await api!.clearSession();
        role = null;
        _serverName = null;
        await gps?.stop(clear: false);
      }
      _changed();
    } finally {
      _refreshingWorkspace = false;
    }
  }

  Future<String?> remoteCommand(
    String name,
    Map<String, dynamic> payload,
  ) async {
    if (serverBusy) return 'A change is already being saved. Please wait.';
    serverBusy = true;
    serverError = null;
    _changed();
    final operation = '$name:${jsonEncode(payload)}';
    final key = _commandKeys.putIfAbsent(operation, pointUuid);
    try {
      final response = await api!.request('POST', '/commands', {
        'name': name,
        'payload': payload,
        'expectedVersion': revision,
        'idempotencyKey': key,
      });
      applyWorkspace(Map<String, dynamic>.from(response['workspace'] as Map));
      lastCommandResult = Map<String, dynamic>.from(
        response['result'] as Map? ?? {},
      );
      final invitation = lastCommandResult['invitation'];
      if (invitation is Map) {
        _invitations[invitation['accountId'] as String] = DemoInvitation(
          accountId: invitation['accountId'] as String,
          email: invitation['email'] as String,
          code: invitation['code'] as String,
          expiresAt: DateTime.parse(
            invitation['expiresAt'] as String,
          ).toLocal(),
        );
      }
      connected = true;
      _commandKeys.remove(operation);
      return null;
    } catch (e) {
      if (e is ApiFailure && e.status != null) _commandKeys.remove(operation);
      serverError = e.toString();
      return serverError;
    } finally {
      serverBusy = false;
      _changed();
    }
  }

  Future<void> remoteVoid(String name, Map<String, dynamic> payload) async {
    await remoteCommand(name, payload);
  }

  Future<String?> remotePassword(String old, String value) async {
    try {
      await api!.request('POST', '/auth/password', {
        'oldPassword': old,
        'newPassword': value,
      });
      return null;
    } catch (e) {
      serverError = e.toString();
      _changed();
      return serverError;
    }
  }

  Future<String?> remoteStartTrip(String id) async {
    gps ??= DriverTrackingService(
      api!,
      ownerId: accountId,
      onChange: () {
        _changed();
      },
    );
    final permissionError = await gps!.requestDriverPermission();
    if (permissionError != null) return permissionError;
    final error = await remoteCommand('trip.start', {'id': id});
    if (error != null) return error;
    try {
      await gps!.start(id);
    } catch (e) {
      serverError = 'Trip started; GPS is unavailable: $e';
      _changed();
      return serverError;
    }
    return null;
  }

  Future<String?> enableDriverTracking(String id) async {
    if (role != UserRole.driver ||
        !ownTrips.any((t) => t.id == id && t.tracking)) {
      return 'Only the assigned driver can enable trip GPS.';
    }
    gps ??= DriverTrackingService(api!, ownerId: accountId, onChange: _changed);
    final error = await gps!.requestDriverPermission();
    if (error != null) return error;
    try {
      await gps!.start(id);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> disconnect() async {
    _workspacePoll?.cancel();
    _workspacePoll = null;
    // Keep unsent points on device; never silently claim that they synced.
    await gps?.stop(clear: false);
    gps?.dispose();
    gps = null;
    try {
      await api!.logout();
    } catch (e) {
      serverError =
          'Signed out on this device. Server logout could not be confirmed: $e';
    }
    role = null;
    _serverName = null;
    liveTracking.clear();
    _changed();
  }

  Map<String, dynamic> tripPayload(DemoTrip t) => {
    'routeId': t.routeId,
    'vehicleId': t.vehicleId,
    'driverId': t.driverId,
    'attendantId': t.attendantId,
    'title': t.title,
    'startTime': t.startTime.toIso8601String(),
    'endTime': t.endTime.toIso8601String(),
    'recurring': t.recurring,
  };
  Map<String, dynamic> draftPayload(VehicleDraft d) => {
    'id': d.id,
    'registration': d.registration,
    'manufacturer': d.manufacturer,
    'model': d.model,
    'year': d.year,
    'capacity': d.capacity,
    'chassis': d.chassis,
    'engine': d.engine,
    'ownership': d.ownership,
    'driverId': d.driverId,
    'attendantId': d.attendantId,
    'photo': d.photo,
    'stage': d.stage,
  };

  String trackingSummary(String tripId) {
    final sample = liveTracking[tripId];
    final captured = DateTime.tryParse(
      sample?['capturedAt']?.toString() ?? '',
    )?.toLocal();
    if (captured == null) {
      return 'No GPS location has been received for this trip.';
    }
    final age = DateTime.now().difference(captured).inSeconds;
    final stale =
        sample?['stale'] == true ||
        !connected ||
        age > ((serverConfig['locationStaleSeconds'] as num?)?.toInt() ?? 30);
    final source = sample?['source'] == 'demo'
        ? 'Demo simulation'
        : stale
        ? 'Last known GPS'
        : 'Driver GPS';
    final time =
        '${captured.hour.toString().padLeft(2, '0')}:${captured.minute.toString().padLeft(2, '0')}:${captured.second.toString().padLeft(2, '0')}';
    final buffer = gps?.tripId == tripId ? gps?.bufferedCount ?? 0 : 0;
    return '$source · $time · ${age < 0 ? 0 : age}s ago${buffer > 0 ? ' · $buffer points waiting to sync' : ''}';
  }

  String get trackingDescription {
    if (!serverMode) {
      return connected
          ? 'Simulated location · local preview'
          : 'Offline preview · simulated buffer';
    }
    if (gps?.lastError != null) return gps!.lastError!;
    if ((gps?.bufferedCount ?? 0) > 0) {
      return '${gps!.bufferedCount} GPS points stored on this device; waiting to sync';
    }
    return 'GPS location is shared only during an assigned active driver trip.';
  }

  void applyWorkspace(Map<String, dynamic> data) {
    List<Map<String, dynamic>> rows(String key) => ((data[key] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    String s(Map m, String k, [String fallback = '']) =>
        m[k]?.toString() ?? fallback;
    int n(Map m, String k, [int fallback = 0]) =>
        (m[k] as num?)?.toInt() ?? fallback;
    bool b(Map m, String k, [bool fallback = false]) =>
        m[k] as bool? ?? fallback;
    DateTime date(dynamic v) =>
        DateTime.tryParse(v?.toString() ?? '')?.toLocal() ?? DateTime.now();
    final u = Map<String, dynamic>.from(data['currentUser'] as Map);
    final school = Map<String, dynamic>.from(data['school'] as Map);
    final r = UserRole.values.where((r) => r.name == u['role']).firstOrNull;
    if (r == null) {
      throw const ApiFailure('Use the web application for this account role.');
    }
    role = r;
    _serverName = s(u, 'name');
    schoolId = s(school, 'id');
    schoolName = s(school, 'name');
    persistentDemo = b(school, 'isDemo');
    selectedAdminId = selectedManagerId = selectedStaffId = selectedParentId =
        s(u, 'id');
    revision = n(data, 'revision');
    serverConfig = Map<String, dynamic>.from(data['config'] as Map? ?? {});
    mandatoryDocumentTypes
      ..clear()
      ..addAll(
        ((school['mandatoryDocumentTypes'] as List?) ?? []).cast<String>(),
      );
    schoolAdministrators
      ..clear()
      ..addAll(
        rows('administrators').map(
          (m) => SchoolAdministrator(
            id: s(m, 'id'),
            name: s(m, 'name'),
            email: s(m, 'email'),
            active: b(m, 'active'),
            primary: b(m, 'primary'),
            contactVerified: b(m, 'contactVerified'),
          ),
        ),
      );
    staffEmails.clear();
    staff
      ..clear()
      ..addAll(
        rows('staff').map((m) {
          staffEmails[s(m, 'id')] = s(m, 'email');
          return StaffMember(
              id: s(m, 'id'),
              name: s(m, 'name'),
              role: UserRole.values.firstWhere((r) => r.name == m['role']),
              phone: s(m, 'phone'),
              status: s(m, 'status'),
              licence: s(m, 'licence'),
              vehicleIds: ((m['vehicleIds'] as List?) ?? []).cast<String>(),
              contactVerified: b(m, 'contactVerified'),
            )
            ..licenceExpiry = m['licenceExpiry'] == null
                ? null
                : date(m['licenceExpiry'])
            ..identityDocument = s(m, 'identityDocument');
        }),
      );
    guardians
      ..clear()
      ..addAll(
        rows('guardians').map(
          (m) => GuardianAccount(
            id: s(m, 'id'),
            name: s(m, 'name'),
            email: s(m, 'email'),
            phone: s(m, 'phone'),
            childIds: ((m['childIds'] as List?) ?? []).cast<String>().toSet(),
            approvedChildIds: ((m['approvedChildIds'] as List?) ?? [])
                .cast<String>()
                .toSet(),
            contactVerified: b(m, 'contactVerified'),
          ),
        ),
      );
    children
      ..clear()
      ..addAll(
        rows('children').map(
          (m) => LinkedChild(
            id: s(m, 'id'),
            name: s(m, 'name'),
            className: s(m, 'className'),
            admissionNumber: s(m, 'admissionNumber'),
            routeId: s(m, 'routeId'),
            stop: s(m, 'stop'),
            initials: s(m, 'initials'),
            approved: b(m, 'approved'),
          ),
        ),
      );
    if (!children.any((c) => c.id == selectedChildId) && children.isNotEmpty) {
      selectedChildId = children.first.id;
    }
    vehicles
      ..clear()
      ..addAll(
        rows('vehicles').map(
          (m) => Vehicle(
            id: s(m, 'id'),
            registration: s(m, 'registration'),
            name: s(m, 'name', 'School bus'),
            model: s(m, 'model'),
            seats: n(m, 'seats', 40),
            status: s(m, 'status'),
            odometer: n(m, 'odometer'),
            fuelPercent: n(m, 'fuelPercent'),
            approved: b(m, 'approved'),
          ),
        ),
      );
    vehicleDrafts.clear();
    for (final m in rows('vehicles')) {
      final id = s(m, 'id');
      vehicleDrafts[id] = VehicleDraft(
        id: id,
        registration: s(m, 'registration'),
        manufacturer: s(m, 'manufacturer'),
        model: s(m, 'model'),
        year: s(m, 'year', '2026'),
        capacity: n(m, 'seats', 40),
        chassis: s(m, 'chassis'),
        engine: s(m, 'engine'),
        ownership: s(m, 'ownership', 'School owned'),
        driverId: s(m, 'driverId'),
        attendantId: s(m, 'attendantId'),
        photo: b(m, 'photo'),
        stage: n(m, 'stage'),
      );
    }
    routes
      ..clear()
      ..addAll(
        rows('routes').map(
          (m) => SchoolRoute(
            id: s(m, 'id'),
            code: s(m, 'code'),
            name: s(m, 'name'),
            distance: s(m, 'distance'),
            geometry: m['geometry'] is Map
                ? Map<String, dynamic>.from(m['geometry'] as Map)
                : null,
            stops: ((m['stops'] as List?) ?? []).map((v) {
              final a = v as Map;
              return RouteStop(
                s(a, 'name'),
                s(a, 'time'),
                latitude: (a['latitude'] as num?)?.toDouble(),
                longitude: (a['longitude'] as num?)?.toDouble(),
              );
            }).toList(),
          ),
        ),
      );
    trips
      ..clear()
      ..addAll(
        rows('trips').map(
          (m) => DemoTrip(
            id: s(m, 'id'),
            routeId: s(m, 'routeId'),
            vehicleId: s(m, 'vehicleId'),
            driverId: s(m, 'driverId'),
            attendantId: s(m, 'attendantId'),
            title: s(m, 'title'),
            startTime: date(m['startTime']),
            endTime: date(m['endTime']),
            status: TripStatus.values.firstWhere((v) => v.name == m['status']),
            driverConfirmed: b(m, 'driverConfirmed'),
            attendantConfirmed: b(m, 'attendantConfirmed'),
            driverCompletion: b(m, 'driverCompletion'),
            attendantCompletion: b(m, 'attendantCompletion'),
            operationalStatus: s(m, 'operationalStatus'),
            delayMinutes: n(m, 'delayMinutes'),
            recurring: b(m, 'recurring'),
            notes: ((m['notes'] as List?) ?? []).cast<String>(),
          ),
        ),
      );
    routeHistory.clear();
    for (final row in rows('trips')) {
      final snapshot = row['routeSnapshot'];
      if (snapshot is! Map) continue;
      routeHistory[s(row, 'id')] = SchoolRoute(
        id: s(snapshot, 'id', s(row, 'routeId')),
        code: s(snapshot, 'code'),
        name: s(snapshot, 'name'),
        distance: s(snapshot, 'distance'),
        geometry: snapshot['geometry'] is Map
            ? Map<String, dynamic>.from(snapshot['geometry'] as Map)
            : null,
        stops: ((snapshot['stops'] as List?) ?? [])
            .map(
              (a) => RouteStop(
                s(a as Map, 'name'),
                s(a, 'time'),
                latitude: (a['latitude'] as num?)?.toDouble(),
                longitude: (a['longitude'] as num?)?.toDouble(),
              ),
            )
            .toList(),
      );
    }
    documents
      ..clear()
      ..addAll(
        rows('documents').map(
          (m) => VehicleDocument(
            id: s(m, 'id'),
            vehicleId: s(m, 'vehicleId'),
            name: s(m, 'name'),
            number: s(m, 'number'),
            expiry: date(m['expiry']),
            status: s(m, 'status'),
            asset: s(m, 'asset'),
            downloadUrl: m['downloadUrl'] as String?,
          ),
        ),
      );
    incidents
      ..clear()
      ..addAll(
        rows('incidents').map(
          (m) => Incident(
            id: s(m, 'id'),
            tripId: s(m, 'tripId'),
            type: s(m, 'type'),
            description: s(m, 'description'),
            reporter: s(m, 'reporter'),
            time: date(m['time']),
            resolved: b(m, 'resolved'),
            resolution: s(m, 'resolution'),
          ),
        ),
      );
    announcements
      ..clear()
      ..addAll(
        rows('announcements').map(
          (m) => Announcement(
            id: s(m, 'id'),
            title: s(m, 'title'),
            message: s(m, 'message'),
            audience: s(m, 'audience'),
            time: date(m['time']),
            status: s(m, 'status'),
            routeId: m['routeId'] as String?,
          ),
        ),
      );
    maintenance
      ..clear()
      ..addAll(
        rows('maintenance').map(
          (m) => MaintenanceRecord(
            id: s(m, 'id'),
            vehicleId: s(m, 'vehicleId'),
            title: s(m, 'title'),
            date: date(m['date']),
            type: s(m, 'type'),
            description: s(m, 'description'),
            cost: (m['cost'] as num?)?.toDouble() ?? 0,
            complete: b(m, 'complete'),
          ),
        ),
      );
    notifications
      ..clear()
      ..addAll(
        rows('notifications').map(
          (m) => AppNotification(
            id: s(m, 'id'),
            title: s(m, 'title'),
            message: s(m, 'message'),
            time: date(m['time']),
            routeId: m['routeId'] as String?,
            read: b(m, 'read'),
          ),
        ),
      );
    audit
      ..clear()
      ..addAll(
        rows('audit').map(
          (m) => AuditEntry(
            s(m, 'action'),
            s(m, 'detail'),
            date(m['time']),
            s(m, 'actor', 'System'),
          ),
        ),
      );
    liveTracking.clear();
    for (final t in rows('tracking')) {
      liveTracking[s(t, 'tripId')] = t;
      if (t['capturedAt'] != null) {
        _locationTimes[s(t, 'tripId')] = date(t['capturedAt']);
      }
    }
    if (gps?.tripId != null) {
      final active = trips.where((t) => t.id == gps!.tripId).firstOrNull;
      if (active?.finished == true) {
        unawaited(gps!.stop(clear: true));
      } else if (active == null || role != UserRole.driver) {
        unawaited(gps!.stop(clear: false));
      }
    }
    _changed();
  }
}
