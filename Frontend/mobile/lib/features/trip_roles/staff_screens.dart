part of 'role_screens.dart';

class _StaffDashboard extends StatelessWidget {
  const _StaffDashboard({
    required this.state,
    required this.role,
    required this.onTrips,
  });
  final AppState state;
  final UserRole role;
  final VoidCallback onTrips;
  @override
  Widget build(BuildContext context) {
    final trips =
        state.ownTrips
            .where((t) => _today(t.startTime, state.today) && !t.finished)
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final next = trips.isEmpty ? null : trips.first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'A good journey starts with you.',
                    style: TextStyle(
                      color: _palette(context).muted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Hello, ${state.profileName.split(' ').first} 👋',
                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.9,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${role.label} · ${_date(state.today)}',
                    style: TextStyle(
                      color: _palette(context).muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            _Avatar(name: state.profileName, radius: 26),
          ],
        ),
        const SizedBox(height: 23),
        _Panel(
          color: _ink,
          child: Stack(
            children: [
              Positioned(
                right: -10,
                bottom: -20,
                child: Icon(
                  Icons.directions_bus_rounded,
                  color: Colors.white.withValues(alpha: .07),
                  size: 160,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: _gold,
                        size: 16,
                      ),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'EVERY JOURNEY. ACCOUNTED FOR.',
                          style: TextStyle(
                            color: _gold,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                  Text(
                    role == UserRole.driver
                        ? 'Ready for the\nroad ahead?'
                        : 'A little care.\nA safer journey.',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      letterSpacing: -.7,
                    ),
                  ),
                  const SizedBox(height: 13),
                  SizedBox(
                    width: 235,
                    child: Text(
                      role == UserRole.driver
                          ? 'Review your vehicle and confirm your presence before your next trip.'
                          : 'Check your assigned trip and confirm your presence independently.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        height: 1.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: _ink,
                    ),
                    onPressed: next == null
                        ? onTrips
                        : () => _open(
                            context,
                            _TripDetails(
                              state: state,
                              tripId: next.id,
                              role: role,
                            ),
                          ),
                    icon: Icon(
                      next?.tracking == true
                          ? Icons.route_rounded
                          : Icons.arrow_forward_rounded,
                      size: 18,
                    ),
                    label: Text(
                      next?.tracking == true
                          ? 'Open active trip'
                          : 'View assigned trip',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _Metric(
              Icons.directions_bus_outlined,
              '${trips.length}',
              'Trips today',
              color: _palette(context).warning,
            ),
            const SizedBox(width: 12),
            _Metric(
              Icons.schedule_rounded,
              next == null ? 'All done' : _time(next.startTime),
              'Next departure',
              color: _palette(context).info,
            ),
          ],
        ),
        _Heading(
          'Your day, at a glance',
          action: 'All trips',
          onAction: onTrips,
        ),
        if (next != null)
          _TripCard(
            state: state,
            trip: next,
            onTap: () async => _open(
              context,
              _TripDetails(state: state, tripId: next.id, role: role),
            ),
          )
        else
          const _Empty(
            'You’re all caught up',
            'Your next assigned trip will appear here.',
          ),
        _MenuRow(
          icon: role == UserRole.driver
              ? Icons.fact_check_outlined
              : Icons.health_and_safety_outlined,
          title: role == UserRole.driver ? 'Vehicle & safety' : 'Safety & care',
          subtitle: role == UserRole.driver
              ? 'Manual checks, fuel and odometer'
              : 'Record checks and share concerns',
          onTap: () async => _open(
            context,
            _RolePage(
              state: state,
              title: role == UserRole.driver
                  ? 'Vehicle & safety'
                  : 'Safety & care',
              builder: () => role == UserRole.driver
                  ? _DriverVehicle(state: state)
                  : _SafetyCare(state: state),
            ),
          ),
        ),
        _MenuRow(
          icon: Icons.campaign_outlined,
          title: 'From your school',
          subtitle: 'Transportation announcements',
          color: _palette(context).warning,
          onTap: () async => _open(context, AnnouncementsScreen(state: state)),
        ),
        const SizedBox(height: 10),
        const _Info(
          'Demo workspace · confirmations, trip updates and notifications are simulated locally.',
          icon: Icons.science_outlined,
        ),
      ],
    );
  }
}

class _TripList extends StatefulWidget {
  const _TripList({required this.state, required this.role});
  final AppState state;
  final UserRole role;
  @override
  State<_TripList> createState() => _TripListState();
}

class _TripListState extends State<_TripList> {
  int _filter = 0;
  @override
  Widget build(BuildContext context) {
    final trips =
        widget.state.ownTrips
            .where(
              (t) => _filter == 0
                  ? _today(t.startTime, widget.state.today) && !t.finished
                  : _filter == 1
                  ? t.startTime.isAfter(widget.state.today) && !t.finished
                  : t.finished,
            )
            .toList()
          ..sort(
            (a, b) => _filter == 2
                ? b.startTime.compareTo(a.startTime)
                : a.startTime.compareTo(b.startTime),
          );
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'My trips',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Your assigned journeys, in one place.',
          style: TextStyle(color: _palette(context).muted, fontSize: 12),
        ),
        const SizedBox(height: 22),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Today')),
            ButtonSegment(value: 1, label: Text('Upcoming')),
            ButtonSegment(value: 2, label: Text('History')),
          ],
          selected: {_filter},
          onSelectionChanged: (v) async => setState(() => _filter = v.first),
          showSelectedIcon: false,
        ),
        const SizedBox(height: 22),
        for (final trip in trips)
          _TripCard(
            state: widget.state,
            trip: trip,
            onTap: () async => _open(
              context,
              _TripDetails(
                state: widget.state,
                tripId: trip.id,
                role: widget.role,
              ),
            ),
          ),
        if (trips.isEmpty)
          const _Empty(
            'No trips here',
            'Assigned trips matching this view will appear here.',
          ),
        const SizedBox(height: 12),
        const _Info(
          'A confirmation belongs to one person. Switch demo accounts to make the other staff member’s independent confirmation.',
        ),
      ],
    );
  }
}

class _TripDetails extends StatelessWidget {
  const _TripDetails({
    required this.state,
    required this.tripId,
    required this.role,
  });
  final AppState state;
  final String tripId;
  final UserRole role;
  @override
  Widget build(BuildContext context) => _RolePage(
    state: state,
    title: 'Trip details',
    builder: () {
      final trip = state.trip(tripId);
      final route = state.routeForTrip(trip);
      final vehicle = state.vehicle(trip.vehicleId);
      final mine = role == UserRole.driver
          ? trip.driverConfirmed
          : trip.attendantConfirmed;
      final ended = role == UserRole.driver
          ? trip.driverCompletion
          : trip.attendantCompletion;
      final upcoming =
          trip.status == TripStatus.scheduled ||
          trip.status == TripStatus.ready;
      final error = state.assignmentError(trip);
      return ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  trip.title,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.8,
                  ),
                ),
              ),
              _Chip(trip.status.label),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '${route.code} · ${route.name} · ${trip.id}',
            style: TextStyle(color: _palette(context).muted, fontSize: 12),
          ),
          const SizedBox(height: 22),
          _Panel(
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      color: _palette(context).success,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${_time(trip.startTime)} – ${_time(trip.endTime)}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      _date(trip.startTime),
                      style: TextStyle(
                        fontSize: 11,
                        color: _palette(context).muted,
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1),
                ),
                Row(
                  children: [
                    Icon(
                      Icons.directions_bus_outlined,
                      color: _palette(context).success,
                      size: 21,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        vehicle.registration,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    _Chip(vehicle.status),
                  ],
                ),
              ],
            ),
          ),
          if (error != null && upcoming)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _Info(
                error,
                icon: Icons.warning_amber_rounded,
                color: _palette(context).danger,
              ),
            ),
          _Heading(upcoming ? 'Before the journey' : 'Trip accountability'),
          _Panel(
            child: Column(
              children: [
                _ConfirmationRow(
                  name: state.member(trip.driverId).name,
                  role: 'Driver',
                  confirmed: trip.driverConfirmed,
                  completed: trip.driverCompletion,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 13),
                  child: Divider(height: 1),
                ),
                _ConfirmationRow(
                  name: state.member(trip.attendantId).name,
                  role: 'Attendant',
                  confirmed: trip.attendantConfirmed,
                  completed: trip.attendantCompletion,
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          if (upcoming) ...[
            if (!mine)
              FilledButton.icon(
                key: const ValueKey('confirm-own-presence'),
                onPressed: () async {
                  final result = await state.confirmPresence(trip.id, role);
                  if (!context.mounted) return;
                  _feedback(
                    context,
                    result ?? 'Your presence has been confirmed.',
                  );
                },
                icon: const Icon(Icons.how_to_reg_outlined, size: 20),
                label: const Text('Confirm my presence'),
              ),
            if (mine)
              _Info(
                'Your presence is confirmed. The other staff member must confirm from their own account.',
                icon: Icons.check_circle_outline_rounded,
                color: _palette(context).success,
              ),
            if (role == UserRole.driver)
              Padding(
                padding: const EdgeInsets.only(top: 11),
                child: FilledButton.icon(
                  key: const ValueKey('start-own-trip'),
                  onPressed:
                      trip.status == TripStatus.ready &&
                          error == null &&
                          state.connected
                      ? () async {
                          final result = await state.startTrip(trip.id);
                          if (!context.mounted) return;
                          _feedback(
                            context,
                            result ??
                                (state.serverMode
                                    ? 'Trip started. Driver GPS is enabled.'
                                    : 'Trip started. Simulated location sharing is on.'),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start trip'),
                ),
              ),
            if (role == UserRole.driver && trip.status != TripStatus.ready)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Both independent staff confirmations are required to start.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    color: _palette(context).muted,
                  ),
                ),
              ),
          ],
          if (trip.tracking || trip.status == TripStatus.completionPending) ...[
            _Panel(
              color: _palette(context).successSurface,
              child: Row(
                children: [
                  Icon(
                    trip.status == TripStatus.completionPending
                        ? Icons.pending_actions_rounded
                        : Icons.radio_button_checked_rounded,
                    color: _palette(context).success,
                    size: 21,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trip.operationalStatus,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          trip.status == TripStatus.completionPending
                              ? 'Awaiting independent completion confirmation'
                              : role == UserRole.driver
                              ? (state.serverMode
                                    ? state.trackingDescription
                                    : 'Simulated trip-scoped location sharing')
                              : 'Assigned trip status · location is not shared with this role',
                          style: TextStyle(
                            color: _palette(context).muted,
                            fontSize: 10,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (state.serverMode &&
                role == UserRole.driver &&
                !ended &&
                [
                  TripStatus.active,
                  TripStatus.interrupted,
                ].contains(trip.status))
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton.icon(
                  onPressed: () async {
                    String reason = '';
                    if (trip.status == TripStatus.active) {
                      final input = TextEditingController();
                      final value = await showDialog<String>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Interrupt this trip'),
                          content: TextField(
                            controller: input,
                            decoration: const InputDecoration(
                              labelText: 'Reason for interruption',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Go back'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(context, input.text.trim()),
                              child: const Text('Confirm interruption'),
                            ),
                          ],
                        ),
                      );
                      input.dispose();
                      if (value == null || value.isEmpty) return;
                      reason = value;
                    }
                    final error = await state.remoteCommand(
                      trip.status == TripStatus.interrupted
                          ? 'trip.resume'
                          : 'trip.interrupt',
                      {'id': trip.id, if (reason.isNotEmpty) 'reason': reason},
                    );
                    if (context.mounted) {
                      _feedback(context, error ?? 'Trip status updated.');
                    }
                  },
                  icon: Icon(
                    trip.status == TripStatus.interrupted
                        ? Icons.play_arrow
                        : Icons.pause_circle_outline,
                  ),
                  label: Text(
                    trip.status == TripStatus.interrupted
                        ? 'Resume trip'
                        : 'Interrupt trip',
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (!ended)
              OutlinedButton.icon(
                key: const ValueKey('confirm-own-completion'),
                onPressed: () async => _confirmEnd(context, trip),
                icon: Icon(
                  role == UserRole.driver
                      ? Icons.stop_circle_outlined
                      : Icons.verified_outlined,
                ),
                label: Text(
                  role == UserRole.driver
                      ? 'End trip · confirm my completion'
                      : 'Confirm my completion',
                ),
              ),
            if (ended)
              _Info(
                'Your completion is recorded. This trip completes when both independent confirmations are present.',
                color: _palette(context).success,
                icon: Icons.check_circle_outline_rounded,
              ),
            if (trip.tracking)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: OutlinedButton.icon(
                  onPressed: () async => _open(
                    context,
                    _IncidentForm(state: state, initialTripId: trip.id),
                  ),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Update trip status / report an issue'),
                ),
              ),
          ],
          if (trip.status == TripStatus.completed)
            _Info(
              'Both staff completion confirmations are recorded. Simulated location sharing has stopped.',
              color: _palette(context).success,
              icon: Icons.task_alt_rounded,
            ),
          _Heading(
            'Route & stops',
            action: 'View route',
            onAction: () => _open(
              context,
              _RoutePage(
                state: state,
                trip: trip,
                showBus: role == UserRole.driver && trip.tracking,
              ),
            ),
          ),
          _Panel(child: _StopTimeline(route: route)),
          if (role == UserRole.driver && trip.tracking) ...[
            const SizedBox(height: 16),
            IllustratedRouteMap(
              tripId: trip.id,
              height: 240,
              showBus: true,
              progress: state.routeProgress(trip.id),
              stale: !state.connected,
              label: 'SIMULATED BUS POSITION · NO LIVE GPS',
            ),
          ],
          _Heading(
            'Trip notes',
            action: 'Add note',
            onAction: () => _noteDialog(context, state, trip.id),
          ),
          if (trip.notes.isEmpty)
            const _Info(
              'Use a trip note to record relevant operational information. Notes retain their author.',
            )
          else
            for (final note in trip.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Panel(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.notes_rounded,
                        color: _palette(context).muted,
                        size: 17,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          note,
                          style: const TextStyle(fontSize: 12, height: 1.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 20),
        ],
      );
    },
  );

  void _confirmEnd(BuildContext context, DemoTrip trip) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          role == UserRole.driver
              ? 'End your assigned trip?'
              : 'Confirm completion?',
        ),
        content: const Text(
          'Confirm only after your duties are complete and the vehicle is safely stopped. The other staff member confirms independently.',
        ),
        actions: [
          TextButton(
            onPressed: () async => Navigator.pop(context, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () async => Navigator.pop(context, true),
            child: const Text('Confirm my completion'),
          ),
        ],
      ),
    );
    if (yes == true && context.mounted) {
      final result = await state.confirmCompletion(trip.id, role);
      if (!context.mounted) return;
      _feedback(
        context,
        result ??
            (trip.status == TripStatus.completed
                ? 'Trip completed. Tracking stopped.'
                : 'Your completion is recorded.'),
      );
    }
  }
}

class _ConfirmationRow extends StatelessWidget {
  const _ConfirmationRow({
    required this.name,
    required this.role,
    required this.confirmed,
    required this.completed,
  });
  final String name, role;
  final bool confirmed, completed;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      _Avatar(
        name: name,
        radius: 18,
        color: role == 'Driver'
            ? _palette(context).success
            : _palette(context).info,
      ),
      const SizedBox(width: 11),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            Text(
              role,
              style: TextStyle(fontSize: 10, color: _palette(context).muted),
            ),
          ],
        ),
      ),
      Icon(
        completed
            ? Icons.task_alt_rounded
            : confirmed
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        color: confirmed ? _palette(context).success : _palette(context).muted,
        size: 20,
      ),
      const SizedBox(width: 5),
      Text(
        completed
            ? 'Completed'
            : confirmed
            ? 'Present'
            : 'Not confirmed',
        style: TextStyle(
          color: confirmed
              ? _palette(context).success
              : _palette(context).muted,
          fontSize: 10,
        ),
      ),
    ],
  );
}

class _RoutePage extends StatelessWidget {
  const _RoutePage({
    required this.state,
    required this.trip,
    required this.showBus,
  });
  final AppState state;
  final DemoTrip trip;
  final bool showBus;
  @override
  Widget build(BuildContext context) => _RolePage(
    state: state,
    title: 'Assigned route',
    builder: () => ListView(
      padding: const EdgeInsets.all(22),
      children: [
        IllustratedRouteMap(
          tripId: trip.id,
          height: 360,
          showBus: showBus,
          progress: state.routeProgress(trip.id),
          stale: !state.connected,
          label: showBus
              ? 'SIMULATED POSITION · LOCAL PREVIEW'
              : 'ASSIGNED ROUTE · VIEW ONLY',
        ),
        const SizedBox(height: 18),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${state.routeForTrip(trip).code} · ${state.routeForTrip(trip).name}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${state.routeForTrip(trip).stops.length} stops · ${state.routeForTrip(trip).distance}',
                style: TextStyle(color: _palette(context).muted, fontSize: 12),
              ),
              const SizedBox(height: 24),
              _StopTimeline(route: state.routeForTrip(trip)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _Info(
          'Review your assigned stops before travelling. In-app turn-by-turn navigation is not available.',
        ),
      ],
    ),
  );
}

void _noteDialog(BuildContext context, AppState state, String tripId) async {
  final controller = TextEditingController();
  final value = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Add a trip note'),
      content: TextField(
        controller: controller,
        minLines: 3,
        maxLines: 6,
        maxLength: 500,
        decoration: const InputDecoration(
          labelText: 'Operational note',
          hintText: 'What should the school team know?',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            if (controller.text.trim().isNotEmpty) {
              Navigator.pop(context, controller.text.trim());
            }
          },
          child: const Text('Save note'),
        ),
      ],
    ),
  );
  if (value != null) {
    state.addTripNote(tripId, value);
    if (context.mounted) _feedback(context, 'Trip note recorded.');
  }
}

class _DriverVehicle extends StatelessWidget {
  const _DriverVehicle({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) {
    final assigned = state
        .member(state.currentStaffId)
        .vehicleIds
        .map(state.vehicle)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'Vehicle & safety',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'A careful check makes a better journey.',
          style: TextStyle(color: _palette(context).muted, fontSize: 12),
        ),
        const SizedBox(height: 22),
        for (final vehicle in assigned) ...[
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: _gold.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        Icons.directions_bus_rounded,
                        color: _palette(context).warning,
                        size: 35,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vehicle.registration,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${vehicle.model} · ${vehicle.seats} seats',
                            style: TextStyle(
                              color: _palette(context).muted,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _Chip(vehicle.status),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(
                      Icons.speed_rounded,
                      color: _palette(context).success,
                      size: 21,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${vehicle.odometer} km',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          Text(
                            'Last manually recorded odometer',
                            style: TextStyle(
                              color: _palette(context).muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () async => _open(
                        context,
                        _VehicleRecordForm(
                          state: state,
                          vehicleId: vehicle.id,
                          type: 'Odometer',
                        ),
                      ),
                      child: const Text('Update'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _MenuRow(
            icon: Icons.fact_check_outlined,
            title: 'Daily vehicle inspection',
            subtitle: 'Tyres, brakes, lights and safety equipment',
            onTap: () async => _open(
              context,
              _InspectionForm(state: state, vehicleId: vehicle.id),
            ),
          ),
          _MenuRow(
            key: ValueKey('fuel-entry-${vehicle.id}'),
            icon: Icons.local_gas_station_outlined,
            title: 'Record fuel entry',
            subtitle: 'Manual quantity, cost and odometer record',
            color: _palette(context).warning,
            onTap: () async => _open(
              context,
              _VehicleRecordForm(
                state: state,
                vehicleId: vehicle.id,
                type: 'Fuel',
              ),
            ),
          ),
          _Heading('Recent manual records'),
          ...state.maintenance
              .where(
                (m) =>
                    m.vehicleId == vehicle.id &&
                    ['Fuel', 'Inspection', 'Odometer'].contains(m.type),
              )
              .take(4)
              .map(
                (m) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                m.title,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              _date(m.date),
                              style: TextStyle(
                                color: _palette(context).muted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          m.description,
                          style: TextStyle(
                            color: _palette(context).muted,
                            fontSize: 11,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 20),
        ],
        const _Info(
          'All vehicle measurements and checks are manually recorded. This demo has no vehicle telemetry connection.',
        ),
      ],
    );
  }
}

class _VehicleRecordForm extends StatefulWidget {
  const _VehicleRecordForm({
    required this.state,
    required this.vehicleId,
    required this.type,
  });
  final AppState state;
  final String vehicleId, type;
  @override
  State<_VehicleRecordForm> createState() => _VehicleRecordFormState();
}

class _VehicleRecordFormState extends State<_VehicleRecordForm> {
  final _form = GlobalKey<FormState>();
  final _litres = TextEditingController();
  final _cost = TextEditingController();
  late final TextEditingController _odometer = TextEditingController(
    text: '${widget.state.vehicle(widget.vehicleId).odometer}',
  );
  @override
  void dispose() {
    _litres.dispose();
    _cost.dispose();
    _odometer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _RolePage(
    state: widget.state,
    title: 'Record ${widget.type.toLowerCase()}',
    builder: () => Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Text(
            widget.state.vehicle(widget.vehicleId).registration,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const _Info(
            'Manual record · stored in this demo session. Review the reading before saving.',
          ),
          const SizedBox(height: 25),
          TextFormField(
            controller: _odometer,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Odometer reading',
              suffixText: 'km',
              prefixIcon: Icon(Icons.speed_outlined),
            ),
            validator: (v) {
              final n = int.tryParse(v ?? '');
              return n == null ||
                      n < widget.state.vehicle(widget.vehicleId).odometer
                  ? 'Enter a reading at least ${widget.state.vehicle(widget.vehicleId).odometer} km.'
                  : null;
            },
          ),
          if (widget.type == 'Fuel') ...[
            const SizedBox(height: 18),
            TextFormField(
              controller: _litres,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Fuel quantity',
                suffixText: 'litres',
                prefixIcon: Icon(Icons.local_gas_station_outlined),
              ),
              validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                  ? 'Enter a positive quantity.'
                  : null,
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _cost,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Total cost',
                prefixText: '₹ ',
              ),
              validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                  ? 'Enter a positive cost.'
                  : null,
            ),
          ],
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: () async {
              if (!_form.currentState!.validate()) return;
              final result = widget.type == 'Fuel'
                  ? await widget.state.recordFuel(
                      widget.vehicleId,
                      litres: double.parse(_litres.text),
                      cost: double.parse(_cost.text),
                      odometer: int.parse(_odometer.text),
                    )
                  : await widget.state.recordOdometer(
                      widget.vehicleId,
                      int.parse(_odometer.text),
                    );
              if (!context.mounted) return;
              if (result != null) {
                _feedback(context, result);
              } else {
                Navigator.pop(context);
                _feedback(
                  context,
                  'Manual ${widget.type.toLowerCase()} record saved.',
                );
              }
            },
            icon: const Icon(Icons.check_rounded),
            label: const Text('Save manual record'),
          ),
        ],
      ),
    ),
  );
}

class _InspectionForm extends StatefulWidget {
  const _InspectionForm({required this.state, required this.vehicleId});
  final AppState state;
  final String vehicleId;
  @override
  State<_InspectionForm> createState() => _InspectionFormState();
}

class _InspectionFormState extends State<_InspectionForm> {
  final _checks = <String, bool>{
    'Tyres and brakes': false,
    'Lights and indicators': false,
    'Mirrors and visibility': false,
    'First-aid and emergency equipment': false,
    'Doors and interior': false,
  };
  final _notes = TextEditingController();
  bool _defect = false;
  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _RolePage(
    state: widget.state,
    title: 'Vehicle inspection',
    builder: () => ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          widget.state.vehicle(widget.vehicleId).registration,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'Check each item after a manual inspection.',
          style: TextStyle(color: _palette(context).muted, fontSize: 12),
        ),
        const SizedBox(height: 20),
        _Panel(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              for (final entry in _checks.entries)
                CheckboxListTile(
                  value: entry.value,
                  title: Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onChanged: (v) async =>
                      setState(() => _checks[entry.key] = v ?? false),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _defect,
          onChanged: (v) async => setState(() => _defect = v),
          title: const Text(
            'A defect needs attention',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            'Record the concern for the school fleet team.',
            style: TextStyle(fontSize: 11, color: _palette(context).muted),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          minLines: 3,
          maxLines: 5,
          decoration: InputDecoration(
            labelText: _defect
                ? 'Describe the defect (required)'
                : 'Inspection notes (optional)',
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _checks.values.every((v) => v)
              ? () async {
                  if (_defect && _notes.text.trim().isEmpty) {
                    _feedback(context, 'Describe the defect before saving.');
                    return;
                  }
                  final details =
                      '${_checks.keys.join(', ')} manually checked.${_notes.text.trim().isNotEmpty ? ' ${_notes.text.trim()}' : ''}';
                  final result = await widget.state.recordInspection(
                    widget.vehicleId,
                    details: details,
                    passed: !_defect,
                  );
                  if (!context.mounted) return;
                  if (result == null) {
                    Navigator.pop(context);
                    _feedback(
                      context,
                      'Inspection recorded for the fleet team.',
                    );
                  } else {
                    _feedback(context, result);
                  }
                }
              : null,
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Save inspection'),
        ),
        const SizedBox(height: 12),
        const _Info(
          'Recording a check does not grant vehicle approval or override a compliance restriction.',
        ),
      ],
    ),
  );
}

class _SafetyCare extends StatefulWidget {
  const _SafetyCare({required this.state});
  final AppState state;
  @override
  State<_SafetyCare> createState() => _SafetyCareState();
}

class _SafetyCareState extends State<_SafetyCare> {
  final _checks = <String, bool>{
    'Aisles and exits are clear': false,
    'Interior is clean and ready': false,
    'First-aid kit is available': false,
    'Emergency equipment checked': false,
  };
  bool _saved = false;
  @override
  Widget build(BuildContext context) {
    final trips = widget.state.ownTrips.where((t) => !t.finished).toList();
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'Safety & care',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Small checks. Thoughtful journeys.',
          style: TextStyle(color: _palette(context).muted, fontSize: 12),
        ),
        const SizedBox(height: 22),
        _Panel(
          color: _palette(context).successSurface,
          child: Row(
            children: [
              Icon(
                Icons.health_and_safety_outlined,
                size: 38,
                color: _palette(context).success,
              ),
              SizedBox(width: 15),
              Expanded(
                child: Text(
                  'Help every journey feel safe, calm and cared for.',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _palette(context).success,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        _Heading('Before your trip'),
        _Panel(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              for (final entry in _checks.entries)
                CheckboxListTile(
                  value: entry.value,
                  title: Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onChanged: (v) async => setState(() {
                    _checks[entry.key] = v ?? false;
                    _saved = false;
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        FilledButton.icon(
          onPressed:
              !_saved && trips.isNotEmpty && _checks.values.every((v) => v)
              ? () async {
                  widget.state.addTripNote(
                    trips.first.id,
                    'Attendant safety and care checks completed: ${_checks.keys.join('; ')}.',
                  );
                  setState(() => _saved = true);
                  _feedback(
                    context,
                    'Safety checks recorded against ${trips.first.id}.',
                  );
                }
              : null,
          icon: Icon(
            _saved ? Icons.check_circle_outline_rounded : Icons.check_rounded,
          ),
          label: Text(
            _saved ? 'Safety checks recorded' : 'Record safety checks',
          ),
        ),
        _Heading('Something needs attention?'),
        _MenuRow(
          icon: Icons.support_agent_rounded,
          title: 'Report a concern',
          subtitle: 'Operational, wellbeing or vehicle concerns',
          color: _palette(context).danger,
          onTap: () async => _open(context, _IncidentForm(state: widget.state)),
        ),
        const SizedBox(height: 14),
        const _Info(
          'Student attendance and boarding actions are outside this release. Safety notes do not create attendance records.',
        ),
      ],
    );
  }
}

class _IncidentPage extends StatelessWidget {
  const _IncidentPage({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => _RolePage(
    state: state,
    title: 'Reports & incidents',
    builder: () {
      final records = state.incidents
          .where((i) => state.ownTrips.any((t) => t.id == i.tripId))
          .toList();
      return ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Text(
            'Keep the school informed.',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            'Share clear updates when safely stopped. The school and relevant parents see a simulated update.',
            style: TextStyle(
              color: _palette(context).muted,
              fontSize: 12,
              height: 1.7,
            ),
          ),
          const SizedBox(height: 22),
          _MenuRow(
            icon: Icons.schedule_rounded,
            title: 'Report a delay',
            subtitle: 'Traffic, road closure or route interruption',
            color: _palette(context).warning,
            onTap: () async => _open(
              context,
              _IncidentForm(state: state, initialType: 'Delayed'),
            ),
          ),
          _MenuRow(
            icon: Icons.build_outlined,
            title: 'Breakdown / vehicle concern',
            subtitle: 'Report a mechanical problem',
            color: _palette(context).danger,
            onTap: () async => _open(
              context,
              _IncidentForm(state: state, initialType: 'Breakdown'),
            ),
          ),
          _MenuRow(
            icon: Icons.flag_outlined,
            title: 'Other operational concern',
            subtitle: 'Safety, wellbeing or other issue',
            color: _palette(context).info,
            onTap: () async => _open(context, _IncidentForm(state: state)),
          ),
          _Heading('Your trip report history'),
          if (records.isEmpty)
            const _Empty(
              'No reports yet',
              'Recorded trip incidents and their updates appear here.',
              icon: Icons.assignment_outlined,
            ),
          for (final record in records)
            Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: _Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            record.type,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        _Chip(
                          record.resolved ? 'Resolved' : 'Open',
                          color: record.resolved
                              ? _palette(context).success
                              : _palette(context).danger,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      record.description,
                      style: const TextStyle(fontSize: 12, height: 1.6),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${record.reporter} · ${_date(record.time)} ${_time(record.time)}\n${record.tripId} · ${record.id}',
                      style: TextStyle(
                        color: _palette(context).muted,
                        fontSize: 10,
                        height: 1.6,
                      ),
                    ),
                    if (record.resolved)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: _Info(
                          record.resolution,
                          color: _palette(context).success,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _IncidentForm extends StatefulWidget {
  const _IncidentForm({
    required this.state,
    this.initialTripId,
    this.initialType,
  });
  final AppState state;
  final String? initialTripId, initialType;
  @override
  State<_IncidentForm> createState() => _IncidentFormState();
}

class _IncidentFormState extends State<_IncidentForm> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _delay = TextEditingController(text: '10');
  late String _type = widget.initialType ?? 'Operational concern';
  String? _tripId;
  bool _safe = false;
  static const types = [
    'Delayed',
    'Stuck in traffic',
    'Breakdown',
    'Route diversion',
    'Trip interrupted',
    'Student concern',
    'Operational concern',
  ];
  @override
  void initState() {
    super.initState();
    final trips = widget.state.ownTrips.where((t) => !t.finished).toList();
    _tripId = widget.initialTripId ?? (trips.isEmpty ? null : trips.first.id);
  }

  @override
  void dispose() {
    _description.dispose();
    _delay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trips = widget.state.ownTrips.where((t) => !t.finished).toList();
    return _RolePage(
      state: widget.state,
      title: 'Share a trip update',
      builder: () => Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            _Info(
              'Use only when safely stopped. This demo records a local incident and a simulated notification to the relevant audience.',
              icon: Icons.health_and_safety_outlined,
              color: _palette(context).success,
            ),
            const SizedBox(height: 24),
            if (trips.isEmpty)
              const _Empty(
                'No assigned trip',
                'You need an assigned, unfinished trip to record an operational report.',
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: _tripId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Assigned trip'),
                items: [
                  for (final t in trips)
                    DropdownMenuItem(
                      value: t.id,
                      child: Text(
                        '${widget.state.routeForTrip(t).code} · ${t.title}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) async => setState(() => _tripId = v),
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<String>(
                initialValue: _type,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Update type'),
                items: [
                  for (final type in types)
                    DropdownMenuItem(
                      value: type,
                      child: Text(
                        type,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) async => setState(() => _type = v!),
              ),
              if (_type == 'Delayed' ||
                  _type == 'Stuck in traffic' ||
                  _type == 'Route diversion') ...[
                const SizedBox(height: 18),
                TextFormField(
                  controller: _delay,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Estimated additional delay',
                    suffixText: 'minutes',
                  ),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return n == null || n < 1 || n > 240
                        ? 'Enter an estimate between 1 and 240 minutes.'
                        : null;
                  },
                ),
                const SizedBox(height: 9),
                Text(
                  'An estimate, rather than a guaranteed arrival time.',
                  style: TextStyle(
                    fontSize: 10,
                    color: _palette(context).muted,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              TextFormField(
                controller: _description,
                minLines: 4,
                maxLines: 6,
                maxLength: 600,
                decoration: const InputDecoration(
                  labelText: 'What happened?',
                  alignLabelWithHint: true,
                  hintText:
                      'Include the reason and useful operational details.',
                ),
                validator: (v) => (v?.trim().length ?? 0) < 8
                    ? 'Add a brief explanation (at least 8 characters).'
                    : null,
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _safe,
                onChanged: (v) async => setState(() => _safe = v ?? false),
                title: const Text(
                  'I am safely stopped or can use this device safely.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: !_safe
                    ? null
                    : () async {
                        if (!_form.currentState!.validate()) return;
                        final result = await widget.state.reportIncident(
                          tripId: _tripId!,
                          type: _type,
                          description: _description.text,
                          delayMinutes:
                              [
                                'Delayed',
                                'Stuck in traffic',
                                'Route diversion',
                              ].contains(_type)
                              ? int.parse(_delay.text)
                              : 0,
                        );
                        if (!context.mounted) return;
                        if (result != null) {
                          _feedback(context, result);
                        } else {
                          Navigator.pop(context);
                          _feedback(
                            context,
                            'Trip update recorded. Relevant demo notifications created.',
                          );
                        }
                      },
                icon: const Icon(Icons.send_outlined, size: 18),
                label: Text(
                  widget.state.serverMode
                      ? 'Publish trip update'
                      : 'Publish simulated trip update',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
