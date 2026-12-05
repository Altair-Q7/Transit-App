part of 'school_admin_screen.dart';

class _PendingTrips extends StatelessWidget {
  const _PendingTrips({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'Pending completion',
    builder: (context) => [
      const Text(
        'An intervention records the reason and keeps the original missing confirmation visible in history.',
      ),
      const SizedBox(height: 18),
      if (!state.trips.any((t) => t.status == TripStatus.completionPending))
        const EmptyState(
          title: 'Nothing awaiting resolution',
          message:
              'Trips missing a staff completion confirmation will appear here.',
        ),
      for (final t in state.trips.where(
        (t) => t.status == TripStatus.completionPending,
      ))
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${t.id} · ${state.route(t.routeId).name}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text(
                'Driver completion: ${t.driverCompletion ? 'Recorded' : 'Missing'}\nAttendant completion: ${t.attendantCompletion ? 'Recorded' : 'Missing'}',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  final reason = await _ask(
                    context,
                    'Resolve pending completion',
                  );
                  if (reason != null && context.mounted) {
                    _result(
                      context,
                      state.resolvePendingCompletion(t.id, reason),
                    );
                  }
                },
                child: const Text('Resolve with recorded reason'),
              ),
            ],
          ),
        ),
    ],
  );
}

class _SchoolNotices extends StatelessWidget {
  const _SchoolNotices({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'School announcements',
    actions: [
      IconButton(
        tooltip: 'Create announcement',
        onPressed: () async => openPage(context, _NoticeForm(state: state)),
        icon: const Icon(Icons.add),
      ),
    ],
    builder: (context) => [
      const Text(
        'School-wide or selected-route notices for approved families. Every revision and withdrawal is recorded.',
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: () async => openPage(context, _NoticeForm(state: state)),
        icon: const Icon(Icons.campaign_outlined),
        label: const Text('Create announcement'),
      ),
      const SizedBox(height: 18),
      for (final a in state.announcements)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(a.title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(a.message),
                const SizedBox(height: 12),
                Text(
                  '${a.audience} · ${a.status}\n${shortDate(a.time)} · ${timeLabel(a.time)}',
                  style: TextStyle(
                    color: AppPalette.of(context).muted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  children: [
                    OutlinedButton(
                      onPressed: () async => openPage(
                        context,
                        _NoticeForm(state: state, notice: a),
                      ),
                      child: const Text('Edit notice'),
                    ),
                    if (a.status != 'Withdrawn')
                      TextButton(
                        onPressed: () async => _result(
                          context,
                          state.saveAnnouncement(
                            id: a.id,
                            title: a.title,
                            message: a.message,
                            routeId: a.routeId,
                            withdraw: true,
                          ),
                        ),
                        child: const Text('Withdraw'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _NoticeForm extends StatefulWidget {
  const _NoticeForm({required this.state, this.notice});
  final AppState state;
  final Announcement? notice;
  @override
  State<_NoticeForm> createState() => _NoticeFormState();
}

class _NoticeFormState extends State<_NoticeForm> {
  late final title = TextEditingController(text: widget.notice?.title),
      message = TextEditingController(text: widget.notice?.message);
  late String audience = widget.notice?.routeId ?? 'school';
  @override
  void dispose() {
    title.dispose();
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AdminPage(
    state: widget.state,
    title: 'Compose announcement',
    builder: (context) => [
      _field(title, 'Announcement title'),
      _field(message, 'Message', lines: 5),
      DropdownButtonFormField<String>(
        initialValue: audience,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Audience'),
        items: [
          const DropdownMenuItem(
            value: 'school',
            child: Text('Whole school · approved parents'),
          ),
          for (final r in widget.state.routes)
            DropdownMenuItem(
              value: r.id,
              child: Text(r.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) async => setState(() => audience = v!),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () async {
          final error = await widget.state.saveAnnouncement(
            id: widget.notice?.id,
            title: title.text,
            message: message.text,
            routeId: audience == 'school' ? null : audience,
          );
          if (!context.mounted) return;
          _result(context, error, success: 'Announcement published.');
          if (error == null) Navigator.pop(context);
        },
        child: Text(
          widget.notice == null ? 'Publish announcement' : 'Publish revision',
        ),
      ),
    ],
  );
}

class _SchoolAudit extends StatelessWidget {
  const _SchoolAudit({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'School audit activity',
    builder: (context) => [
      const Text(
        'Read-only history of school actions and the person who performed them.',
      ),
      const SizedBox(height: 18),
      for (final e in state.audit.reversed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.action,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(e.detail),
                const SizedBox(height: 10),
                Text(
                  '${e.actor} · ${shortDate(e.time)} ${timeLabel(e.time)}',
                  style: TextStyle(
                    color: AppPalette.of(context).muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _SchoolRecords extends StatelessWidget {
  const _SchoolRecords({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'Maintenance & manual records',
    builder: (context) => [
      const Text(
        'School Administrator overview. Fleet Managers and assigned Drivers record manual operations in their own workspaces.',
      ),
      const SizedBox(height: 20),
      for (final r in state.maintenance)
        Card(
          child: ListTile(
            leading: const Icon(Icons.build_outlined),
            title: Text(r.title),
            subtitle: Text(
              '${state.vehicle(r.vehicleId).registration}\n${r.description}\n${shortDate(r.date)} · ₹${r.cost.toStringAsFixed(0)} · ${r.complete ? 'Completed' : 'Open'}',
            ),
          ),
        ),
    ],
  );
}

class _SchoolSettings extends StatelessWidget {
  const _SchoolSettings({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'School settings',
    builder: (context) => [
      Text(state.schoolName, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      Text('School ID: ${state.schoolId}'),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: () async {
          final name = await _ask(
            context,
            'Edit school profile',
            initial: state.schoolName,
            label: 'School name',
          );
          if (name != null && context.mounted) {
            _result(context, state.setSchoolProfileName(name));
          }
        },
        child: const Text('Edit school profile'),
      ),
      OutlinedButton.icon(
        onPressed: () async => openPage(context, _SchoolAudit(state: state)),
        icon: const Icon(Icons.history_edu_outlined),
        label: const Text('Audit activity'),
      ),
      const SectionHeading('School administrators'),
      const Text(
        'An invitation is inactive until contact acceptance. The school must always retain an active administrator.',
      ),
      const SizedBox(height: 14),
      for (final a in state.schoolAdministrators)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  a.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(a.email),
                const SizedBox(height: 6),
                StatusChip(
                  a.primary
                      ? 'Primary administrator'
                      : a.active
                      ? 'Active'
                      : a.contactVerified
                      ? 'Inactive'
                      : 'Invitation pending',
                ),
                const SizedBox(height: 10),
                if (!a.contactVerified)
                  _invitationReference(context, state, a.id),
                if (!a.contactVerified && !state.serverMode)
                  OutlinedButton(
                    onPressed: () async =>
                        state.simulateAdministratorAcceptance(a.id),
                    child: const Text('Simulate invitation acceptance'),
                  ),
                if (state.serverMode && a.active && !a.primary)
                  TextButton(
                    onPressed: () => _result(
                      context,
                      state.remoteCommand('administrator.primary', {
                        'id': a.id,
                      }),
                    ),
                    child: const Text('Make primary administrator'),
                  ),
                OutlinedButton(
                  onPressed:
                      (a.active &&
                              state.schoolAdministrators
                                      .where((x) => x.active)
                                      .length ==
                                  1) ||
                          (!a.active && !a.contactVerified)
                      ? null
                      : () async => _result(
                          context,
                          state.setAdministratorActive(a.id, !a.active),
                        ),
                  child: Text(
                    a.active
                        ? 'Deactivate administrator'
                        : 'Activate administrator',
                  ),
                ),
              ],
            ),
          ),
        ),
      TextButton.icon(
        onPressed: () async =>
            openPage(context, _AdminInvitation(state: state)),
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Invite school administrator'),
      ),
      const SectionHeading('Mock institution document policy'),
      const Text(
        'This checklist is configurable demonstration policy, not a legal determination. Existing operational gates re-evaluate changed requirements.',
      ),
      const SizedBox(height: 12),
      for (final type in {
        ...state.mandatoryDocumentTypes,
        'Registration certificate',
        'Insurance',
        'Fitness certificate',
        'Permit',
        'Pollution certificate',
        'Road tax receipt',
      })
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(type),
          value: state.mandatoryDocumentTypes.contains(type),
          onChanged: (v) async =>
              _result(context, state.setRequiredDocument(type, v!)),
        ),
    ],
  );
}

class _AdminInvitation extends StatefulWidget {
  const _AdminInvitation({required this.state});
  final AppState state;
  @override
  State<_AdminInvitation> createState() => _AdminInvitationState();
}

class _AdminInvitationState extends State<_AdminInvitation> {
  final name = TextEditingController(), email = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AdminPage(
    state: widget.state,
    title: 'Invite school administrator',
    builder: (context) => [
      _field(name, 'Full name'),
      _field(
        email,
        'Administrator email',
        keyboard: TextInputType.emailAddress,
      ),
      const Text(
        'The invited administrator must verify their contact before the school can activate the account.',
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () async {
          final error = await widget.state.inviteAdministrator(
            name.text,
            email.text,
          );
          if (!context.mounted) return;
          _result(context, error);
          if (error == null) Navigator.pop(context);
        },
        child: const Text('Create demo invitation'),
      ),
    ],
  );
}

class _SchoolRoutes extends StatelessWidget {
  const _SchoolRoutes({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'Routes & stops',
    actions: [
      IconButton(
        tooltip: 'Create route',
        onPressed: () async =>
            openPage(context, _SchoolRouteForm(state: state)),
        icon: const Icon(Icons.add),
      ),
    ],
    builder: (context) => [
      for (final r in state.routes)
        _tile(
          context,
          Icons.route_outlined,
          r.name,
          '${r.code} · ${r.stops.length} ordered stops',
          _SchoolRouteForm(state: state, route: r),
        ),
    ],
  );
}

class _SchoolRouteForm extends StatefulWidget {
  const _SchoolRouteForm({required this.state, this.route});
  final AppState state;
  final SchoolRoute? route;
  @override
  State<_SchoolRouteForm> createState() => _SchoolRouteFormState();
}

class _EditableStop {
  _EditableStop([RouteStop? stop])
    : name = TextEditingController(text: stop?.name ?? ''),
      time = TextEditingController(text: stop?.time ?? '08:00'),
      latitude = TextEditingController(text: stop?.latitude?.toString() ?? ''),
      longitude = TextEditingController(
        text: stop?.longitude?.toString() ?? '',
      );
  final TextEditingController name, time, latitude, longitude;
  void dispose() {
    name.dispose();
    time.dispose();
    latitude.dispose();
    longitude.dispose();
  }
}

class _SchoolRouteFormState extends State<_SchoolRouteForm> {
  late final name = TextEditingController(text: widget.route?.name);
  late final stops = [
    for (final stop
        in widget.route?.stops ??
            const [
              RouteStop('School', '07:30'),
              RouteStop('New stop', '08:00'),
            ])
      _EditableStop(stop),
  ];
  final List<_EditableStop> retired = [];
  bool saving = false;
  @override
  void dispose() {
    name.dispose();
    for (final s in [...stops, ...retired]) {
      s.dispose();
    }
    super.dispose();
  }

  Future<void> findStop(_EditableStop stop) async {
    final query = TextEditingController(text: stop.name.text);
    List<dynamic> results = [];
    String? error;
    bool loading = false;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Find a stop address'),
          content: SizedBox(
            width: 440,
            height: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: query,
                  decoration: const InputDecoration(
                    labelText: 'Street, place or address',
                  ),
                ),
                const SizedBox(height: 12),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: AppPalette.of(context).danger),
                  ),
                if (loading) const LinearProgressIndicator(),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final result in results)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            result['label'].toString(),
                            style: const TextStyle(fontSize: 12),
                          ),
                          onTap: () {
                            stop.name.text = result['label'].toString();
                            stop.latitude.text = result['latitude'].toString();
                            stop.longitude.text = result['longitude']
                                .toString();
                            Navigator.pop(context);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: loading
                  ? null
                  : () async {
                      if (query.text.trim().length < 3) {
                        update(() => error = 'Enter at least 3 characters.');
                        return;
                      }
                      update(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final data = await widget.state.api!.request(
                          'GET',
                          '/maps/search?q=${Uri.encodeQueryComponent(query.text.trim())}',
                        );
                        if (context.mounted) {
                          update(
                            () => results = (data['results'] as List?) ?? [],
                          );
                        }
                      } catch (e) {
                        if (context.mounted) update(() => error = e.toString());
                      } finally {
                        if (context.mounted) update(() => loading = false);
                      }
                    },
              child: const Text('Find address'),
            ),
          ],
        ),
      ),
    );
    query.dispose();
    if (mounted) setState(() {});
  }

  Future<void> save() async {
    if (saving) return;
    final records = <RouteStop>[];
    for (final stop in stops) {
      final lat = double.tryParse(stop.latitude.text),
          lon = double.tryParse(stop.longitude.text);
      if (widget.state.serverMode &&
          (lat == null || lon == null || lat.abs() > 90 || lon.abs() > 180)) {
        showFeedback(
          context,
          'Each stop needs a valid latitude and longitude.',
        );
        return;
      }
      if (widget.state.serverMode &&
          !RegExp(
            r'^([01]\d|2[0-3]):[0-5]\d$',
          ).hasMatch(stop.time.text.trim())) {
        showFeedback(
          context,
          'Use a 24-hour planned time such as 07:30 for every stop.',
        );
        return;
      }
      records.add(
        RouteStop(
          stop.name.text.trim(),
          stop.time.text.trim(),
          latitude: lat,
          longitude: lon,
        ),
      );
    }
    setState(() => saving = true);
    final error = await widget.state.saveSchoolRoute(
      widget.route?.id ?? '',
      name.text,
      records,
    );
    if (!mounted) return;
    String? routeMessage;
    if (error == null &&
        widget.state.serverMode &&
        widget.state.serverConfig['geoapifyConfigured'] == true) {
      try {
        final id = widget.state.lastCommandResult['id'] ?? widget.route?.id;
        if (id != null) {
          await widget.state.api!.request('POST', '/maps/route', {
            'waypoints': records
                .map((s) => {'latitude': s.latitude, 'longitude': s.longitude})
                .toList(),
            'mode': 'bus',
            'saveRouteId': id,
          });
          await widget.state.refreshWorkspace();
        }
      } catch (e) {
        routeMessage = 'Stops saved. Road routing is unavailable: $e';
      }
    }
    if (!mounted) return;
    setState(() => saving = false);
    _result(context, error, success: routeMessage ?? 'Ordered route saved.');
    if (error == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => _AdminPage(
    state: widget.state,
    title: widget.route == null ? 'Create school route' : 'Edit school route',
    builder: (context) => [
      _field(name, 'Route name'),
      Text(
        widget.state.serverMode
            ? 'Stops have real map coordinates and are visited in this order. Completed trips retain their original route.'
            : 'Stops are ordered. Completed trip history retains its original route.',
      ),
      const SizedBox(height: 18),
      for (var i = 0; i < stops.length; i++)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _field(stops[i].name, 'Stop ${i + 1} name'),
                _field(stops[i].time, 'Planned time · HH:mm'),
                if (widget.state.serverMode) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: saving ? null : () => findStop(stops[i]),
                      icon: const Icon(Icons.search),
                      label: const Text('Find stop address'),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _field(
                          stops[i].latitude,
                          'Latitude',
                          keyboard: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _field(
                          stops[i].longitude,
                          'Longitude',
                          keyboard: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                Wrap(
                  spacing: 10,
                  children: [
                    TextButton(
                      onPressed: i == 0 || saving
                          ? null
                          : () => setState(() {
                              final previous = stops[i - 1];
                              stops[i - 1] = stops[i];
                              stops[i] = previous;
                            }),
                      child: const Text('Move up'),
                    ),
                    TextButton(
                      onPressed: stops.length <= 2 || saving
                          ? null
                          : () =>
                                setState(() => retired.add(stops.removeAt(i))),
                      child: const Text('Remove stop'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      TextButton.icon(
        onPressed: saving
            ? null
            : () => setState(() => stops.add(_EditableStop())),
        icon: const Icon(Icons.add),
        label: const Text('Add stop'),
      ),
      const SizedBox(height: 18),
      FilledButton(
        onPressed: saving ? null : save,
        child: Text(saving ? 'Saving route…' : 'Save ordered route'),
      ),
    ],
  );
}
