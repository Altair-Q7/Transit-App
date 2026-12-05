part of 'role_screens.dart';

DemoTrip? _childTrip(AppState state, LinkedChild child) {
  final trips = state.ownTrips
      .where((t) => t.routeId == child.routeId)
      .toList();
  final active = trips
      .where((t) => t.tracking || t.status == TripStatus.completionPending)
      .toList();
  if (active.isNotEmpty) return active.first;
  final today =
      trips
          .where((t) => _today(t.startTime, state.today) && !t.finished)
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
  if (today.isNotEmpty) return today.first;
  trips.sort((a, b) => b.startTime.compareTo(a.startTime));
  return trips.isEmpty ? null : trips.first;
}

class _ParentDashboard extends StatelessWidget {
  const _ParentDashboard({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) {
    if (state.approvedChildren.isEmpty) {
      return const _Empty(
        'Your school connection',
        'Approved child relationships will appear once your school completes its review.',
        icon: Icons.family_restroom_rounded,
      );
    }
    final child = state.selectedChild;
    final trip = _childTrip(state, child);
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
                    'A little peace of mind, every day.',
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
                    state.schoolName,
                    style: TextStyle(
                      color: _palette(context).muted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            _Avatar(name: state.profileName, radius: 25),
          ],
        ),
        const SizedBox(height: 23),
        _ChildSelector(state: state),
        const SizedBox(height: 15),
        _Panel(
          color: _ink,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.directions_bus_rounded,
                    color: _gold,
                    size: 24,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      trip?.tracking == true
                          ? 'THE JOURNEY IS UNDERWAY'
                          : trip?.status == TripStatus.completed
                          ? 'JOURNEY COMPLETE'
                          : 'A NEW JOURNEY AWAITS',
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .9,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                trip?.tracking == true
                    ? '${child.name.split(' ').first}’s bus is\non the way.'
                    : trip?.status == TripStatus.completed
                    ? 'A safe arrival.\nA good day ahead.'
                    : 'Stay close to\ntheir journey.',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.9,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                trip == null
                    ? 'Your school will share the transportation assignment.'
                    : '${state.routeForTrip(trip).code} · ${state.routeForTrip(trip).name}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 8),
              if (trip != null)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _Chip(trip.status.label, color: _gold),
                    if (trip.tracking)
                      _Chip(trip.operationalStatus, color: Colors.white),
                  ],
                ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _ink,
                ),
                onPressed: () => _open(
                  context,
                  _RolePage(
                    state: state,
                    title: 'Bus tracking',
                    builder: () => _ParentTracking(state: state),
                  ),
                ),
                icon: const Icon(Icons.near_me_outlined, size: 18),
                label: Text(
                  trip?.tracking == true
                      ? 'View simulated bus location'
                      : 'View transportation status',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.route_rounded,
                title: 'Trip details',
                subtitle: 'Route & schedule',
                onTap: trip == null
                    ? null
                    : () => _open(
                        context,
                        _ParentTripDetails(
                          state: state,
                          tripId: trip.id,
                          childId: child.id,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickAction(
                icon: Icons.campaign_outlined,
                title: 'School notices',
                subtitle: 'Latest announcements',
                onTap: () => _open(context, AnnouncementsScreen(state: state)),
              ),
            ),
          ],
        ),
        _Heading('Your stop'),
        _Panel(
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _palette(context).successSurface,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.location_on_outlined,
                  color: _palette(context).success,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.stop,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${state.route(child.routeId).code} · School-approved assignment',
                      style: TextStyle(
                        color: _palette(context).muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _Heading(
          'Latest updates',
          action: 'View all',
          onAction: () => _open(context, NotificationsScreen(state: state)),
        ),
        if (state.visibleNotifications.isEmpty)
          const _Info(
            'Relevant trip updates and school notices will appear here.',
          )
        else
          for (final item in state.visibleNotifications.take(2))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Panel(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      item.read
                          ? Icons.notifications_none_rounded
                          : Icons.notifications_active_outlined,
                      color: _palette(context).success,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            item.message,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _palette(context).muted,
                              fontSize: 11,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 16),
        const _Info(
          'We show the assigned bus, never an individual student’s location.',
          icon: Icons.privacy_tip_outlined,
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => _Panel(
    padding: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: _palette(context).warning, size: 25),
            const SizedBox(height: 15),
            Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(fontSize: 10, color: _palette(context).muted),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ChildSelector extends StatelessWidget {
  const _ChildSelector({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) {
    final child = state.selectedChild;
    return _Panel(
      padding: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
        leading: _Avatar(name: child.name, color: _palette(context).info),
        title: Text(
          child.name,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          child.className,
          style: TextStyle(color: _palette(context).muted, fontSize: 11),
        ),
        trailing: const Icon(Icons.keyboard_arrow_down_rounded),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Choose your child',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Only school-approved relationships are shown.',
                    style: TextStyle(
                      fontSize: 11,
                      color: _palette(context).muted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (final c in state.approvedChildren)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: _Avatar(
                        name: c.name,
                        color: _palette(context).info,
                      ),
                      title: Text(
                        c.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${c.className} · ${state.route(c.routeId).code}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: c.id == child.id
                          ? Icon(
                              Icons.check_circle_rounded,
                              color: _palette(context).success,
                            )
                          : null,
                      onTap: () {
                        state.setSelectedChild(c.id);
                        Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ParentTracking extends StatefulWidget {
  const _ParentTracking({required this.state});
  final AppState state;
  @override
  State<_ParentTracking> createState() => _ParentTrackingState();
}

class _ParentTrackingState extends State<_ParentTracking> {
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    if (state.approvedChildren.isEmpty) {
      return const _Empty(
        'No approved transportation link',
        'Your school must approve your child relationship first.',
      );
    }
    final child = state.selectedChild;
    final trip = _childTrip(state, child);
    final active = trip?.tracking == true;
    final connected = state.connected;
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'A view of the journey.',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          state.serverMode
              ? 'Driver GPS · assigned school route'
              : 'Simulated bus tracking · fictional demonstration',
          style: TextStyle(color: _palette(context).muted, fontSize: 11),
        ),
        const SizedBox(height: 18),
        _ChildSelector(state: state),
        const SizedBox(height: 16),
        IllustratedRouteMap(
          tripId: trip?.id,
          routeId: state.selectedChild.routeId,
          height: 345,
          showBus: active,
          stale: !connected,
          progress: trip == null ? .48 : state.routeProgress(trip.id),
          label: active
              ? connected
                    ? 'SIMULATED LOCATION · LOCAL DEMO'
                    : 'LAST KNOWN POSITION · DEMO OFFLINE'
              : 'ASSIGNED ROUTE · NO ACTIVE TRACKING',
        ),
        const SizedBox(height: 16),
        if (trip != null)
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _gold.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.directions_bus_rounded,
                        color: _palette(context).warning,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${state.routeForTrip(trip).code} · ${trip.title}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            state.vehicle(trip.vehicleId).registration,
                            style: TextStyle(
                              fontSize: 10,
                              color: _palette(context).muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _Chip(trip.status.label),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 15),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      active
                          ? connected
                                ? Icons.sensors_rounded
                                : Icons.wifi_off_rounded
                          : Icons.schedule_rounded,
                      color: active && !connected
                          ? _palette(context).danger
                          : _palette(context).success,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            active
                                ? connected
                                      ? (state.serverMode
                                            ? 'Server updates connected'
                                            : 'Simulated updates connected')
                                      : 'Connection lost · last known position'
                                : trip.status == TripStatus.completed
                                ? 'Trip completed · location sharing stopped'
                                : trip.status == TripStatus.completionPending
                                ? 'Pending completion · awaiting staff confirmation'
                                : 'Tracking begins after authorised trip start',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            active
                                ? (state.serverMode
                                      ? state.trackingSummary(trip.id)
                                      : 'Last sample: ${_time(state.locationUpdatedAt(trip.id))} · ${_date(state.locationUpdatedAt(trip.id))}\n${trip.operationalStatus}${trip.delayMinutes > 0 ? ' · estimated additional delay ${trip.delayMinutes} min' : ''}')
                                : '${child.stop} · ${state.route(child.routeId).code}',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.7,
                              color: _palette(context).muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (active) ...[
                  const SizedBox(height: 13),
                  Text(
                    'Scheduled arrival ${_time(trip.endTime)}${trip.delayMinutes > 0 ? ' · additional delay estimate ${trip.delayMinutes} min' : ''}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    state.serverMode
                        ? 'Scheduled time; traffic and GPS availability affect actual arrival.'
                        : 'Demo schedule and estimates; no live arrival prediction.',
                    style: TextStyle(
                      color: _palette(context).muted,
                      fontSize: 10,
                    ),
                  ),
                ],
                const SizedBox(height: 13),
                TextButton.icon(
                  onPressed: () => _open(
                    context,
                    _ParentTripDetails(
                      state: state,
                      tripId: trip.id,
                      childId: child.id,
                    ),
                  ),
                  icon: const Icon(Icons.route_rounded, size: 17),
                  label: const Text('View trip details'),
                ),
              ],
            ),
          ),
        if (active && !state.serverMode) ...[
          _Heading('Try the tracking demo'),
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.science_outlined,
                      color: _palette(context).info,
                      size: 18,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'SIMULATION CONTROLS',
                      style: TextStyle(
                        fontSize: 9,
                        color: _palette(context).info,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: connected,
                  onChanged: state.setConnected,
                  title: const Text(
                    'Simulated connection',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  subtitle: Text(
                    connected
                        ? 'New sample displayed every 10 seconds'
                        : 'Parent view retains the timestamped last sample',
                    style: TextStyle(
                      color: _palette(context).muted,
                      fontSize: 10,
                    ),
                  ),
                ),
                const Divider(),
                Text(
                  '${state.bufferedLocations(trip!.id)} coordinate samples in the simulated device queue',
                  style: TextStyle(
                    fontSize: 11,
                    color: _palette(context).muted,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    state.advanceDemoLocation(trip.id);
                    _feedback(
                      context,
                      connected
                          ? 'New simulated position displayed.'
                          : 'Sample buffered locally; last known position retained.',
                    );
                  },
                  icon: const Icon(Icons.skip_next_rounded, size: 18),
                  label: const Text('Advance simulated location'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Offline samples are ordered and deduplicated on simulated reconnection. No location permission or network service is used.',
                  style: TextStyle(
                    fontSize: 10,
                    color: _palette(context).muted,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        const _Info(
          'This view tracks the assigned school bus. It never shows another family’s transportation or an individual child’s location.',
          icon: Icons.shield_outlined,
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _ParentTripDetails extends StatelessWidget {
  const _ParentTripDetails({
    required this.state,
    required this.tripId,
    required this.childId,
  });
  final AppState state;
  final String tripId, childId;
  @override
  Widget build(BuildContext context) => _RolePage(
    state: state,
    title: 'Trip information',
    builder: () {
      final children = state.approvedChildren
          .where((c) => c.id == childId)
          .toList();
      final trips = state.ownTrips.where((t) => t.id == tripId).toList();
      if (children.isEmpty ||
          trips.isEmpty ||
          children.first.routeId != trips.first.routeId) {
        return const _Empty(
          'This trip is unavailable',
          'The school-approved transportation relationship does not permit this view.',
          icon: Icons.lock_outline_rounded,
        );
      }
      final child = children.first;
      final trip = trips.first;
      final route = state.routeForTrip(trip);
      return ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Text(
            trip.title,
            style: const TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${route.code} · ${route.name}',
            style: TextStyle(color: _palette(context).muted, fontSize: 12),
          ),
          const SizedBox(height: 18),
          _Panel(
            child: Row(
              children: [
                _Avatar(name: child.name, color: _palette(context).info),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        child.className,
                        style: TextStyle(
                          fontSize: 11,
                          color: _palette(context).muted,
                        ),
                      ),
                    ],
                  ),
                ),
                _Chip(trip.status.label),
              ],
            ),
          ),
          _Heading('Journey details'),
          _Panel(
            child: Column(
              children: [
                _DetailLine(
                  Icons.calendar_today_outlined,
                  _date(trip.startTime),
                  '${_time(trip.startTime)} – ${_time(trip.endTime)}',
                ),
                const Divider(height: 27),
                _DetailLine(
                  Icons.directions_bus_outlined,
                  state.vehicle(trip.vehicleId).registration,
                  state.vehicle(trip.vehicleId).model,
                ),
                const Divider(height: 27),
                _DetailLine(
                  Icons.info_outline_rounded,
                  trip.operationalStatus,
                  trip.delayMinutes > 0
                      ? 'Estimated additional delay: ${trip.delayMinutes} minutes'
                      : 'Latest recorded trip status',
                ),
              ],
            ),
          ),
          _Heading('Your route & assigned stop'),
          _Panel(
            child: _StopTimeline(route: route, selectedStop: child.stop),
          ),
          const SizedBox(height: 16),
          const _Info(
            'Times are the demonstration schedule. An estimated delay does not guarantee an arrival time.',
          ),
          const SizedBox(height: 20),
          _MenuRow(
            icon: Icons.support_agent_rounded,
            title: 'Need assistance?',
            subtitle: 'Find school transport support details',
            onTap: () => _open(context, HelpScreen(state: state)),
          ),
        ],
      );
    },
  );
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: _palette(context).success, size: 22),
      const SizedBox(width: 13),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: _palette(context).muted,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ChildrenPanel extends StatelessWidget {
  const _ChildrenPanel({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(22),
    children: [
      const Text(
        'A connection you can trust.',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: -.7,
        ),
      ),
      const SizedBox(height: 9),
      Text(
        'These relationships are approved and managed by your school.',
        style: TextStyle(
          color: _palette(context).muted,
          fontSize: 12,
          height: 1.7,
        ),
      ),
      const SizedBox(height: 22),
      for (final child in state.approvedChildren)
        Padding(
          padding: const EdgeInsets.only(bottom: 15),
          child: _Panel(
            child: Column(
              children: [
                Row(
                  children: [
                    _Avatar(
                      name: child.name,
                      color: _palette(context).info,
                      radius: 25,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            child.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            child.className,
                            style: TextStyle(
                              color: _palette(context).muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _Chip('Approved', color: _palette(context).success),
                  ],
                ),
                const Divider(height: 30),
                _DetailLine(
                  Icons.badge_outlined,
                  child.admissionNumber,
                  'School admission reference',
                ),
                const SizedBox(height: 16),
                _DetailLine(
                  Icons.location_on_outlined,
                  child.stop,
                  '${state.route(child.routeId).code} · ${state.route(child.routeId).name}',
                ),
                const SizedBox(height: 17),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      state.setSelectedChild(child.id);
                      final trip = _childTrip(state, child);
                      if (trip != null) {
                        _open(
                          context,
                          _ParentTripDetails(
                            state: state,
                            tripId: trip.id,
                            childId: child.id,
                          ),
                        );
                      }
                    },
                    child: const Text('View transportation information'),
                  ),
                ),
              ],
            ),
          ),
        ),
      const _Info(
        'To update a relationship or transportation assignment, contact your school. Parent accounts cannot add children.',
        icon: Icons.verified_user_outlined,
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: () => _open(context, HelpScreen(state: state)),
        icon: const Icon(Icons.support_agent_rounded, size: 18),
        label: const Text('School transport support'),
      ),
    ],
  );
}

class _ParentHistory extends StatefulWidget {
  const _ParentHistory({required this.state});
  final AppState state;
  @override
  State<_ParentHistory> createState() => _ParentHistoryState();
}

class _ParentHistoryState extends State<_ParentHistory> {
  int _filter = 0;
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    if (state.approvedChildren.isEmpty) {
      return const _Empty(
        'No approved transportation link',
        'Your school-approved trips will appear here.',
      );
    }
    final child = state.selectedChild;
    final trips =
        state.ownTrips
            .where(
              (t) =>
                  t.routeId == child.routeId &&
                  (_filter == 0
                      ? _today(t.startTime, state.today)
                      : t.finished),
            )
            .toList()
          ..sort((a, b) => b.startTime.compareTo(a.startTime));
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'Their journeys, together.',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          'Trip information for your approved children.',
          style: TextStyle(fontSize: 11, color: _palette(context).muted),
        ),
        const SizedBox(height: 20),
        _ChildSelector(state: state),
        const SizedBox(height: 20),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Today')),
            ButtonSegment(value: 1, label: Text('History')),
          ],
          selected: {_filter},
          onSelectionChanged: (v) => setState(() => _filter = v.first),
          showSelectedIcon: false,
        ),
        const SizedBox(height: 22),
        for (final trip in trips)
          _TripCard(
            state: state,
            trip: trip,
            onTap: () => _open(
              context,
              _ParentTripDetails(
                state: state,
                tripId: trip.id,
                childId: child.id,
              ),
            ),
          ),
        if (trips.isEmpty)
          const _Empty(
            'No journeys in this view',
            'Relevant completed trips will remain in history.',
          ),
      ],
    );
  }
}
