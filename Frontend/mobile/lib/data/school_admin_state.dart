part of 'app_state.dart';

/// School administration shares the local domain state with the other mobile
/// roles. Future services must enforce these rules independently on the server.
extension SchoolAdministration on AppState {
  void seedAdministration() {
    schoolName = 'St. Carlos Higher Secondary School';
    mandatoryDocumentTypes
      ..clear()
      ..addAll([
        'Registration certificate',
        'Insurance',
        'Fitness certificate',
      ]);
    routeHistory.clear();
    selectedAdminId = 'admin-1';
    selectedManagerId = 'manager-1';
    if (!staff.any((s) => s.id == 'manager-1')) {
      staff.add(
        StaffMember(
          id: 'manager-1',
          name: 'Arun Thomas',
          phone: '9000000002',
          licence: '',
          role: UserRole.fleetManager,
          status: 'Verified',
          vehicleIds: ['bus-1', 'bus-2', 'bus-3'],
        ),
      );
    }
    guardians
      ..clear()
      ..addAll([
        GuardianAccount(
          id: 'parent-1',
          name: 'James Joseph',
          email: 'james@stcarlos.demo',
          phone: '9000000031',
          childIds: {'child-1', 'child-2'},
          approvedChildIds: {'child-1', 'child-2'},
        ),
        GuardianAccount(
          id: 'parent-2',
          name: 'Priya Menon',
          email: 'priya@stcarlos.demo',
          phone: '9000000032',
          childIds: {'child-2'},
          approvedChildIds: {'child-2'},
        ),
        GuardianAccount(
          id: 'parent-3',
          name: 'Fathima Ali',
          email: 'fathima@stcarlos.demo',
          phone: '9000000033',
          childIds: {'child-3'},
          approvedChildIds: {'child-3'},
        ),
      ]);
    schoolAdministrators
      ..clear()
      ..add(
        SchoolAdministrator(
          id: 'admin-1',
          name: 'Dr. Meera Nair',
          email: 'admin@stcarlos.demo',
          active: true,
          primary: true,
          contactVerified: true,
        ),
      );
    staffEmails
      ..clear()
      ..addAll({
        'manager-1': 'fleet@stcarlos.demo',
        'driver-1': 'ramesh@stcarlos.demo',
        'driver-2': 'suresh@stcarlos.demo',
        'driver-3': 'bilal@stcarlos.demo',
        'attendant-1': 'anitha@stcarlos.demo',
        'attendant-2': 'nisha@stcarlos.demo',
        'attendant-3': 'mary@stcarlos.demo',
      });
    for (final person in staff.where((s) => s.role == UserRole.driver)) {
      person.licenceExpiry = person.id == 'driver-3'
          ? DateTime(2026, 11, 20)
          : DateTime(2028, 6, 30);
    }
    vehicleDrafts.clear();
    for (final bus in vehicles) {
      final assigned = trips.where((t) => t.vehicleId == bus.id).firstOrNull;
      vehicleDrafts[bus.id] = VehicleDraft(
        id: bus.id,
        registration: bus.registration,
        manufacturer: bus.model.split(' ').first,
        model: bus.model,
        capacity: bus.seats,
        chassis: 'DEMO-CHASSIS-${bus.id}',
        engine: 'DEMO-ENGINE-${bus.id}',
        driverId: assigned?.driverId ?? '',
        attendantId: assigned?.attendantId ?? '',
        photo: true,
        stage: 4,
      );
    }
  }

  FutureOr<String?> inviteStaff({
    required String name,
    required String email,
    required String phone,
    required UserRole staffRole,
  }) {
    if (serverMode) {
      return remoteCommand('staff.invite', {
        'name': name,
        'email': email,
        'phone': phone,
        'staffRole': staffRole.name,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (![
      UserRole.driver,
      UserRole.attendant,
      UserRole.fleetManager,
    ].contains(staffRole)) {
      return 'Choose a transport staff role.';
    }
    if (name.trim().isEmpty ||
        !email.contains('@') ||
        phone.replaceAll(RegExp(r'\D'), '').length < 10) {
      return 'Enter a name, valid email and phone.';
    }
    final conflict = contactConflict(email: email, phone: phone);
    if (conflict != null) return conflict;
    final id = 'staff-${staff.length + 1}';
    staff.add(
      StaffMember(
        id: id,
        name: name.trim(),
        role: staffRole,
        phone: phone.trim(),
        status: 'Not Submitted',
        contactVerified: false,
        licence: '',
        vehicleIds: [],
      ),
    );
    staff.last.identityDocument = '';
    staffEmails[id] = _emailKey(email);
    _issueInvitation(id, email);
    _audit(
      'Staff invited',
      '$name · ${staffRole.label} · local invitation pending contact and document submission',
    );
    _changed();
    return null;
  }

  FutureOr<String?> submitStaffReview(
    String id, {
    required String identity,
    String licence = '',
    DateTime? expiry,
  }) {
    if (serverMode) {
      return remoteCommand('staff.submit', {
        'id': id,
        'identity': identity,
        'licence': licence,
        if (expiry != null) 'expiry': expiry.toIso8601String().split('T').first,
      });
    }
    if (!isSchoolAdmin && !(role == member(id).role && accountId == id)) {
      return 'Only the account holder or authorised school reviewer may submit records.';
    }
    final person = member(id);
    if (!isSchoolAdmin &&
        trips.any(
          (t) => t.tracking && (t.driverId == id || t.attendantId == id),
        )) {
      return 'Complete your active trip before submitting replacement documents.';
    }
    if (!isSchoolAdmin &&
        (!person.contactVerified || person.status == 'Suspended')) {
      return 'Contact activation and an unsuspended account are required before self-submission.';
    }
    if (identity.trim().isEmpty) {
      return 'Record the submitted identity document.';
    }
    if (person.role == UserRole.driver &&
        (licence.trim().isEmpty || expiry == null || expiry.isBefore(today))) {
      return 'A submitted licence with a future expiry is required.';
    }
    final previous =
        'Identity ${person.identityDocument}; licence ${person.licence}; expiry ${person.licenceExpiry?.toIso8601String() ?? "Not applicable"}';
    person.identityDocument = identity.trim();
    if (person.role == UserRole.driver) {
      person.licence = licence.trim();
      person.licenceExpiry = expiry;
    }
    person.status = 'Submitted';
    _audit(
      'Staff documents submitted',
      '$id · $previous → Identity ${person.identityDocument}; licence ${person.licence}; expiry ${person.licenceExpiry?.toIso8601String() ?? "Not applicable"} · pending independent school review',
    );
    _changed();
    return null;
  }

  FutureOr<String?> reviewStaff(
    String id, {
    required bool approve,
    required String reason,
  }) {
    if (serverMode) {
      return remoteCommand('staff.review', {
        'id': id,
        'approve': approve,
        'reason': reason,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (reason.trim().isEmpty) return 'Record a verification reason.';
    final person = member(id);
    if (approve &&
        (!person.contactVerified ||
            person.identityDocument.isEmpty ||
            (person.role == UserRole.driver &&
                (person.licence.isEmpty ||
                    person.licenceExpiry == null ||
                    person.licenceExpiry!.isBefore(today))))) {
      return 'Valid submitted identity and driving licence records are required.';
    }
    final old = person.status;
    person.status = approve ? 'Verified' : 'Rejected';
    _audit(
      'Staff verification decision',
      '$id · $old → ${person.status} · ${reason.trim()}',
    );
    _changed();
    return null;
  }

  FutureOr<String?> suspendStaff(String id, String reason) {
    if (serverMode) {
      return remoteCommand('staff.suspend', {'id': id, 'reason': reason});
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (reason.trim().isEmpty) return 'Record a suspension reason.';
    member(id).status = 'Suspended';
    _audit('Staff suspended', '$id · ${reason.trim()}');
    _changed();
    return null;
  }

  FutureOr<String?> saveStudent({
    String? id,
    required String name,
    required String className,
    required String admission,
    required String routeId,
    required String stop,
  }) {
    if (serverMode) {
      return remoteCommand('student.save', {
        'id': ?id,
        'name': name,
        'className': className,
        'admission': admission,
        'routeId': routeId,
        'stop': stop,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if ([name, className, admission, stop].any((x) => x.trim().isEmpty)) {
      return 'Complete the student and assignment details.';
    }
    if (children.any(
      (c) => c.id != id && c.admissionNumber == admission.trim(),
    )) {
      return 'Admission numbers must be unique.';
    }
    final chosen = route(routeId);
    if (!chosen.stops.any((s) => s.name == stop)) {
      return 'Choose a stop on the selected route.';
    }
    final value = LinkedChild(
      id: id ?? 'student-${children.length + 1}',
      name: name.trim(),
      className: className.trim(),
      admissionNumber: admission.trim(),
      routeId: routeId,
      stop: stop,
      initials: name.trim().split(' ').map((p) => p[0]).take(2).join(),
      approved: true,
    );
    final index = children.indexWhere((c) => c.id == value.id);
    if (index < 0) {
      children.add(value);
    } else {
      children[index] = value;
    }
    _audit(
      'Student transport assignment saved',
      '${value.id} · $routeId · $stop',
    );
    _changed();
    return null;
  }

  FutureOr<String?> inviteGuardian({
    required String name,
    required String email,
    required String phone,
    required String childId,
  }) {
    if (serverMode) {
      return remoteCommand('guardian.invite', {
        'name': name,
        'email': email,
        'phone': phone,
        'childId': childId,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (name.trim().isEmpty ||
        !email.contains('@') ||
        phone.replaceAll(RegExp(r'\D'), '').length < 10) {
      return 'Complete valid guardian contact details.';
    }
    if (!children.any((c) => c.id == childId)) {
      return 'Choose a registered student.';
    }
    final conflict = contactConflict(email: email, phone: phone);
    if (conflict != null) return conflict;
    guardians.add(
      GuardianAccount(
        id: 'guardian-${guardians.length + 1}',
        name: name.trim(),
        email: _emailKey(email),
        phone: phone.trim(),
        childIds: {childId},
        approvedChildIds: {},
        contactVerified: false,
      ),
    );
    _issueInvitation(guardians.last.id, email);
    _audit(
      'Guardian invited',
      '$name · pending contact verification and school relationship approval',
    );
    _changed();
    return null;
  }

  FutureOr<String?> updateGuardianLink(
    String guardianId,
    String childId, {
    required bool approved,
  }) {
    if (serverMode) {
      return remoteCommand('guardian.link', {
        'guardianId': guardianId,
        'childId': childId,
        'approved': approved,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    final guardian = guardians.firstWhere((g) => g.id == guardianId);
    if (!children.any((c) => c.id == childId)) {
      return 'Choose a registered student.';
    }
    if (approved && !guardian.contactVerified) {
      return 'Contact verification does not prove guardianship; verify the contact first, then review this relationship.';
    }
    guardian.childIds.add(childId);
    if (approved) {
      guardian.approvedChildIds.add(childId);
    } else {
      guardian.approvedChildIds.remove(childId);
    }
    _audit(
      approved ? 'Parent relationship approved' : 'Parent relationship revoked',
      '$guardianId · $childId',
    );
    _changed();
    return null;
  }

  void simulateGuardianAcceptance(String id) {
    if (serverMode) return;
    if (!isSchoolAdmin) return;
    _markContactAccepted(id);
    _audit(
      'Demo guardian contact verified',
      '$id · OTP simulation only; relationship still requires approval',
    );
    _changed();
  }

  List<String> vehicleApprovalIssues(String id) {
    final issues = <String>[];
    final draft = vehicleDrafts[id];
    if (draft == null ||
        [
          draft.registration,
          draft.manufacturer,
          draft.model,
          draft.chassis,
          draft.engine,
        ].any((s) => s.trim().isEmpty)) {
      issues.add('Complete the vehicle registration details.');
    }
    if (draft == null || !draft.photo) {
      issues.add('Add the identification photo.');
    }
    for (final type in mandatoryDocumentTypes) {
      if (!documents.any(
        (d) =>
            d.vehicleId == id &&
            d.name == type &&
            d.status == 'Verified' &&
            !d.expiry.isBefore(today),
      )) {
        issues.add('$type must be valid and school-verified.');
      }
    }
    final driver = staff
        .where((s) => s.id == draft?.driverId && s.role == UserRole.driver)
        .firstOrNull;
    final attendant = staff
        .where(
          (s) => s.id == draft?.attendantId && s.role == UserRole.attendant,
        )
        .firstOrNull;
    if (driver?.eligible != true || attendant?.eligible != true) {
      issues.add('Assign an eligible driver and attendant.');
    }
    return issues;
  }

  FutureOr<String?> saveVehicleDraft(
    VehicleDraft draft, {
    bool submit = false,
  }) {
    if (serverMode) {
      return remoteCommand('vehicle.draft', {
        ...draftPayload(draft),
        'submit': submit,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (vehicles.any(
      (v) =>
          v.id != draft.id &&
          v.registration == draft.registration.trim() &&
          draft.registration.trim().isNotEmpty,
    )) {
      return 'Registration numbers must be unique.';
    }
    final existing = vehicles.where((v) => v.id == draft.id).firstOrNull;
    if (existing != null &&
        trips.any((t) => t.vehicleId == draft.id && t.tracking)) {
      return 'Complete the active trip before changing vehicle records.';
    }
    vehicleDrafts[draft.id] = draft;
    final value = Vehicle(
      id: draft.id,
      registration: draft.registration.trim().isEmpty
          ? 'Draft vehicle'
          : draft.registration.trim(),
      name:
          existing?.name ??
          'Bus ${(vehicles.length + 1).toString().padLeft(2, '0')}',
      model: draft.model,
      seats: draft.capacity,
      status: submit ? 'Under Review' : 'Draft',
      odometer: existing?.odometer ?? 0,
      fuelPercent: existing?.fuelPercent ?? 0,
      approved: false,
    );
    final index = vehicles.indexWhere((v) => v.id == value.id);
    if (index < 0) {
      vehicles.add(value);
    } else {
      vehicles[index] = value;
    }
    _audit(
      submit
          ? 'Vehicle submitted for review'
          : 'Vehicle registration draft saved',
      '${draft.id} · step ${draft.stage + 1}',
    );
    _changed();
    return null;
  }

  FutureOr<String?> reviewVehicleDocument(
    String id, {
    required bool approve,
    required String reason,
  }) {
    if (serverMode) {
      return remoteCommand('vehicle.document.review', {
        'id': id,
        'approve': approve,
        'reason': reason,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (reason.trim().isEmpty) return 'Record the review decision.';
    final doc = documents.firstWhere((d) => d.id == id);
    if (approve &&
        (doc.expiry.isBefore(today) || doc.status == 'Not Uploaded')) {
      return 'An expired or missing document cannot be verified.';
    }
    doc.status = approve ? 'Verified' : 'Rejected';
    vehicle(doc.vehicleId).approved = false;
    vehicle(doc.vehicleId).status = 'Under Review';
    _audit(
      'Vehicle document reviewed',
      '$id · ${doc.status} · ${reason.trim()}',
    );
    _changed();
    return null;
  }

  FutureOr<String?> approveVehicle(String id) {
    if (serverMode) {
      return remoteCommand('vehicle.approve', {'id': id});
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    final issues = vehicleApprovalIssues(id);
    if (issues.isNotEmpty) return issues.join('\n');
    final bus = vehicle(id);
    bus.approved = true;
    bus.status = 'Operational';
    final draft = vehicleDrafts[id]!;
    for (final staffId in [draft.driverId, draft.attendantId]) {
      if (!member(staffId).vehicleIds.contains(id)) {
        member(staffId).vehicleIds.add(id);
      }
    }
    _audit(
      'Vehicle operational approval',
      '$id · mandatory checks passed in local demo',
    );
    _changed();
    return null;
  }

  FutureOr<String?> resolvePendingCompletion(String id, String reason) {
    if (serverMode) {
      return remoteCommand('trip.resolve', {'id': id, 'reason': reason});
    }
    if (!isSchoolAdmin) {
      return 'Only a School Administrator may resolve pending completion.';
    }
    final value = trip(id);
    if (value.status != TripStatus.completionPending || reason.trim().isEmpty) {
      return 'Choose a pending trip and record the intervention reason.';
    }
    value.status = TripStatus.completed;
    _buffered.remove(id);
    _locationTimes.remove(id);
    _notify(
      'Trip completed',
      'School administrator resolved the completion record.',
      value.routeId,
    );
    _audit(
      'Pending completion resolved',
      '$id · missing staff confirmation retained · ${reason.trim()}',
    );
    _changed();
    return null;
  }

  FutureOr<String?> saveAnnouncement({
    String? id,
    required String title,
    required String message,
    String? routeId,
    bool withdraw = false,
  }) {
    if (serverMode) {
      return remoteCommand('announcement.save', {
        'id': ?id,
        'title': title,
        'message': message,
        'routeId': routeId,
        'withdraw': withdraw,
      });
    }
    if (!isSchoolAdmin) {
      return 'Only a School Administrator may publish school announcements.';
    }
    if (title.trim().isEmpty || message.trim().isEmpty) {
      return 'Enter a title and message.';
    }
    final old = announcements.where((a) => a.id == id).firstOrNull;
    final value = Announcement(
      id: id ?? 'ann-${announcements.length + 1}',
      title: title.trim(),
      message: message.trim(),
      audience: routeId == null ? 'Whole school' : route(routeId).name,
      routeId: routeId,
      time: today,
      status: withdraw ? 'Withdrawn' : 'Published',
    );
    if (old == null) {
      announcements.insert(0, value);
    } else {
      announcements[announcements.indexOf(old)] = value;
    }
    notifications.insert(
      0,
      AppNotification(
        id: 'notice-${notifications.length + 1}',
        title: withdraw ? 'Announcement withdrawn' : 'School announcement',
        message: value.title,
        time: today,
        routeId: routeId,
      ),
    );
    _audit(
      withdraw
          ? 'Announcement withdrawn'
          : old == null
          ? 'Announcement published'
          : 'Announcement updated',
      '${value.id} · ${old?.message ?? "New"} → ${value.message} · ${value.audience}',
    );
    _changed();
    return null;
  }

  FutureOr<String?> inviteAdministrator(String name, String email) {
    if (serverMode) {
      return remoteCommand('administrator.invite', {
        'name': name,
        'email': email,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (name.trim().isEmpty ||
        !email.contains('@') ||
        contactConflict(email: email) != null) {
      return 'Enter a name and a unique administrator email.';
    }
    schoolAdministrators.add(
      SchoolAdministrator(
        id: 'admin-${schoolAdministrators.length + 1}',
        name: name.trim(),
        email: _emailKey(email),
      ),
    );
    _issueInvitation(schoolAdministrators.last.id, email);
    _audit(
      'School administrator invited',
      '$email · inactive until contact verification',
    );
    _changed();
    return null;
  }

  FutureOr<String?> setAdministratorActive(String id, bool value) {
    if (serverMode) {
      return remoteCommand('administrator.activate', {
        'id': id,
        'active': value,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    final admin = schoolAdministrators.firstWhere((a) => a.id == id);
    if (!value && schoolAdministrators.where((a) => a.active).length <= 1) {
      return 'The school must retain at least one active administrator.';
    }
    if (value && !admin.contactVerified) {
      return 'Accept and verify the invitation first.';
    }
    admin.active = value;
    if (!value && admin.primary) {
      admin.primary = false;
      schoolAdministrators.firstWhere((a) => a.active).primary = true;
    }
    _audit(
      value ? 'Administrator activated' : 'Administrator deactivated',
      '$id · Primary continuity preserved',
    );
    if (!value && selectedAdminId == id) role = null;
    _changed();
    return null;
  }

  void simulateAdministratorAcceptance(String id) {
    if (serverMode) return;
    if (!isSchoolAdmin) return;
    _markContactAccepted(id);
    _audit(
      'Demo administrator contact verified',
      '$id · local invitation acceptance',
    );
    _changed();
  }

  FutureOr<String?> submitVehicleDocument(
    String vehicleId,
    String type,
    String number,
    DateTime expiry,
  ) {
    if (serverMode) {
      return remoteCommand('vehicle.document.submit', {
        'vehicleId': vehicleId,
        'type': type,
        'number': number,
        'expiry': expiry.toIso8601String().split('T').first,
        'demoAsset': persistentDemo,
      });
    }
    if (!canManageFleet) return 'School staff access required.';
    if (number.trim().isEmpty || expiry.isBefore(today)) {
      return 'Enter a document reference and a future expiry date.';
    }
    final existing = documents
        .where((d) => d.vehicleId == vehicleId && d.name == type)
        .firstOrNull;
    final asset = type.toLowerCase().contains('insurance')
        ? 'assets/insurance.png'
        : type.toLowerCase().contains('fitness')
        ? 'assets/fitness.png'
        : 'assets/registration.png';
    if (existing == null) {
      documents.add(
        VehicleDocument(
          id: 'doc-${documents.length + 1}',
          vehicleId: vehicleId,
          name: type,
          number: number.trim(),
          expiry: expiry,
          status: 'Uploaded',
          asset: asset,
        ),
      );
    } else {
      documents[documents.indexOf(existing)] = VehicleDocument(
        id: existing.id,
        vehicleId: vehicleId,
        name: type,
        number: number.trim(),
        expiry: expiry,
        status: 'Uploaded',
        asset: asset,
      );
    }
    vehicle(vehicleId).approved = false;
    vehicle(vehicleId).status = 'Under Review';
    _audit(
      'Vehicle document submitted',
      '$vehicleId · $type · local fictional attachment, verification pending',
    );
    _changed();
    return null;
  }

  FutureOr<String?> saveSchoolRoute(
    String id,
    String name,
    List<RouteStop> stops,
  ) {
    if (serverMode) {
      return remoteCommand('route.save', {
        'id': id,
        'name': name,
        'stops': stops
            .map(
              (s) => {
                'name': s.name,
                'time': s.time,
                'latitude': s.latitude,
                'longitude': s.longitude,
              },
            )
            .toList(),
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (name.trim().isEmpty ||
        stops.length < 2 ||
        stops.any((s) => s.name.trim().isEmpty || s.time.trim().isEmpty)) {
      return 'Name the route and provide at least two ordered stops with planned times.';
    }
    if (trips.any((t) => t.routeId == id && t.tracking)) {
      return 'Complete active trips before changing this route.';
    }
    final old = routes.where((r) => r.id == id).firstOrNull;
    if (old != null) {
      for (final t in trips.where((t) => t.routeId == id && t.finished)) {
        routeHistory.putIfAbsent(
          t.id,
          () => SchoolRoute(
            id: old.id,
            code: old.code,
            name: old.name,
            stops: List.of(old.stops),
            distance: old.distance,
          ),
        );
      }
    }
    final value = SchoolRoute(
      id: id,
      code: old?.code ?? 'R${routes.length + 1}',
      name: name.trim(),
      stops: stops,
      distance: old?.distance ?? 'Illustrative route',
    );
    if (old == null) {
      routes.add(value);
    } else {
      routes[routes.indexOf(old)] = value;
    }
    _notify(
      'Route updated',
      '${value.name} route information has changed in this demonstration.',
      id,
    );
    _audit('Route updated', '$id · completed route snapshots retained');
    _changed();
    return null;
  }

  SchoolRoute routeForTrip(DemoTrip value) =>
      routeHistory[value.id] ?? route(value.routeId);

  FutureOr<String?> setSchoolProfileName(String value) {
    if (serverMode) {
      return remoteCommand('school.profile', {'name': value});
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (value.trim().isEmpty) return 'Enter the school name.';
    final previous = schoolName;
    schoolName = value.trim();
    _audit('School profile updated', '$previous → $schoolName');
    _changed();
    return null;
  }

  FutureOr<String?> setRequiredDocument(String type, bool required) {
    if (serverMode) {
      return remoteCommand('school.documentPolicy', {
        'type': type,
        'required': required,
      });
    }
    if (!isSchoolAdmin) return 'School Administrator access required.';
    if (type.trim().isEmpty) return 'Name the document requirement.';
    if (!required &&
        mandatoryDocumentTypes.length == 1 &&
        mandatoryDocumentTypes.contains(type)) {
      return 'Retain at least one mandatory requirement in the demo policy.';
    }
    if (required) {
      if (!mandatoryDocumentTypes.contains(type)) {
        mandatoryDocumentTypes.add(type.trim());
      }
    } else {
      mandatoryDocumentTypes.remove(type);
    }
    for (final bus in vehicles) {
      if (vehicleApprovalIssues(bus.id).isNotEmpty) {
        bus.approved = false;
        bus.status = 'Restricted';
      }
    }
    _audit(
      'Mock institution checklist updated',
      '$type · ${required ? 'Required' : 'Optional'}',
    );
    _changed();
    return null;
  }
}
