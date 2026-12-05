part of 'school_admin_screen.dart';

/// The school website's dashboard hierarchy, arranged for the available width.
class _SchoolDashboard extends StatelessWidget {
  const _SchoolDashboard({required this.state, required this.onNavigate});

  final AppState state;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final active = state.trips.where((trip) => trip.tracking).toList();
    final vehicleReviews = state.vehicles
        .where(
          (bus) =>
              !bus.eligible || state.vehicleApprovalIssues(bus.id).isNotEmpty,
        )
        .toList();
    final operational = state.vehicles.length - vehicleReviews.length;
    final staffReviews = state.staff
        .where((person) => !person.eligible)
        .toList();
    final incidents = state.incidents.where((item) => !item.resolved).toList();
    final attentionCount =
        vehicleReviews.length + staffReviews.length + incidents.length;
    final today =
        state.trips
            .where((trip) => DateUtils.isSameDay(trip.startTime, state.today))
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final names = state.profileName.split(' ');
    final greeting = names.first == 'Dr.' && names.length > 1
        ? names.take(2).join(' ')
        : names.first;
    final day = const [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ][state.today.weekday - 1];

    return ListView(
      key: const PageStorageKey('school-dashboard'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Text(
          '$day, ${shortDate(state.today)}'.toUpperCase(),
          style: TextStyle(
            color: AppPalette.of(context).muted,
            fontSize: 11,
            letterSpacing: 1,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Good morning, $greeting',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'Your school transportation, at a glance.',
          style: TextStyle(color: AppPalette.of(context).muted),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () => openPage(context, TripFormScreen(state: state)),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Create trip'),
            ),
            OutlinedButton.icon(
              onPressed: () => onNavigate('Trip Scheduling'),
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: const Text('View schedules'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _stats(context, [
          _SchoolDashboardStat(
            'Operational buses',
            '$operational',
            'of ${state.vehicles.length} registered vehicles',
            Icons.directions_bus_outlined,
            AppPalette.of(context).warning,
            () => onNavigate('Fleet & Vehicles'),
          ),
          _SchoolDashboardStat(
            'Active trips',
            '${active.length}',
            'Journeys in progress',
            Icons.route_outlined,
            AppPalette.of(context).info,
            () => onNavigate('Trip Monitoring'),
          ),
          _SchoolDashboardStat(
            'Transport students',
            '${state.children.length}',
            'School-managed records',
            Icons.groups_outlined,
            AppPalette.of(context).success,
            () => onNavigate('Students & Parents'),
          ),
          _SchoolDashboardStat(
            'Needs attention',
            '$attentionCount',
            'Compliance & open incidents',
            Icons.warning_amber_rounded,
            AppPalette.of(context).danger,
            () => onNavigate('Incidents & Reports'),
          ),
        ]),
        const SizedBox(height: 20),
        _paired(
          context,
          _monitoring(context, active),
          _attention(context, vehicleReviews, staffReviews, incidents),
        ),
        const SizedBox(height: 20),
        _trips(context, today),
        const SizedBox(height: 20),
        _paired(
          context,
          _readiness(context, operational),
          _announcements(context),
        ),
      ],
    );
  }

  Widget _stats(BuildContext context, List<_SchoolDashboardStat> stats) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final columns = scale > 1.4 || constraints.maxWidth < 280
              ? 1
              : constraints.maxWidth >= 840
              ? 4
              : 2;
          final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final stat in stats)
                SizedBox(
                  width: width,
                  child: _SchoolDashboardCard(
                    onTap: stat.onTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                stat.label,
                                style: TextStyle(
                                  color: AppPalette.of(context).muted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: stat.color.withValues(alpha: .09),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                stat.icon,
                                size: 20,
                                color: stat.color,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          stat.value,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          stat.subtitle,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppPalette.of(context).muted,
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

  Widget _paired(BuildContext context, Widget left, Widget right) =>
      LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= 900 &&
                MediaQuery.textScalerOf(context).scale(1) < 1.4
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: left),
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: right),
                ],
              )
            : Column(children: [left, const SizedBox(height: 20), right]),
      );

  Widget _monitoring(BuildContext context, List<DemoTrip> active) {
    final trip = active.firstOrNull;
    return _SchoolDashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SchoolDashboardHeading(
            title: 'Your fleet on the move',
            subtitle: '${active.length} active · bus locations and trip status',
            action: 'View monitoring',
            onAction: () => onNavigate('Trip Monitoring'),
          ),
          const SizedBox(height: 14),
          IllustratedRouteMap(
            tripId: trip?.id,
            height: 245,
            showBus: trip != null,
            stale: !state.connected,
            progress: trip == null ? 0 : state.routeProgress(trip.id),
            interactive: false,
            label: 'ILLUSTRATIVE MAP · SIMULATED LOCATIONS',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _SchoolDashboardLegend(
                'On schedule',
                AppPalette.of(context).success,
              ),
              _SchoolDashboardLegend(
                'Last known position',
                AppPalette.of(context).warning,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Trip-scoped visibility · Not to scale',
            style: TextStyle(fontSize: 11, color: AppPalette.of(context).muted),
          ),
        ],
      ),
    );
  }

  Widget _attention(
    BuildContext context,
    List<Vehicle> vehicleReviews,
    List<StaffMember> staffReviews,
    List<Incident> incidents,
  ) => _SchoolDashboardCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SchoolDashboardHeading(
          title: 'Needs your attention',
          subtitle: 'A little follow-up makes a big difference.',
        ),
        if (vehicleReviews.isEmpty && staffReviews.isEmpty && incidents.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('All caught up. No open reviews or incidents.'),
          ),
        for (final bus in vehicleReviews.take(2))
          _vehicleAttention(context, bus),
        for (final person in staffReviews.take(2))
          _SchoolDashboardAction(
            icon: Icons.verified_user_outlined,
            color: AppPalette.of(context).warning,
            title:
                person.role == UserRole.driver &&
                    person.licenceExpiry?.isBefore(state.today) == true
                ? 'Driving licence renewal'
                : 'Staff verification required',
            subtitle: '${person.name} · ${person.role.label}',
            detail: 'School verification needed',
            onTap: () =>
                openPage(context, _StaffReview(state: state, person: person)),
          ),
        for (final incident in incidents.take(1))
          _SchoolDashboardAction(
            icon: Icons.warning_amber_rounded,
            color: AppPalette.of(context).info,
            title: incident.type,
            subtitle: '${incident.id} · ${incident.tripId}',
            detail: 'Operational follow-up',
            onTap: () => onNavigate('Incidents & Reports'),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppPalette.of(context).success.withValues(alpha: .05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Eligibility checks keep every journey accountable.',
            style: TextStyle(color: AppPalette.of(context).muted, fontSize: 11),
          ),
        ),
      ],
    ),
  );

  Widget _vehicleAttention(BuildContext context, Vehicle bus) {
    final expired = state.documents
        .where(
          (document) =>
              document.vehicleId == bus.id &&
              state.mandatoryDocumentTypes.contains(document.name) &&
              document.expiry.isBefore(state.today),
        )
        .firstOrNull;
    return _SchoolDashboardAction(
      icon: Icons.description_outlined,
      color: AppPalette.of(context).danger,
      title: expired == null
          ? 'Vehicle approval required'
          : 'Vehicle document expired',
      subtitle: '${bus.name} · ${expired?.name ?? bus.status}',
      detail: 'Operational access blocked',
      onTap: () => openPage(context, _VehicleReview(state: state, id: bus.id)),
    );
  }

  Widget _trips(
    BuildContext context,
    List<DemoTrip> trips,
  ) => _SchoolDashboardCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SchoolDashboardHeading(
          title: "Today's trips",
          subtitle: '${trips.length} scheduled journeys · all sessions',
          action: 'View all trips',
          onAction: () => onNavigate('Trip Scheduling'),
        ),
        if (trips.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('No trips scheduled today.'),
          ),
        for (final trip in trips)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => openPage(
              context,
              ManagerTripDetailScreen(state: state, tripId: trip.id),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        trip.id,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      StatusChip(trip.status.label),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.routeForTrip(trip).name,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${timeLabel(trip.startTime)} → ${timeLabel(trip.endTime)}',
                    style: TextStyle(
                      color: AppPalette.of(context).muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${state.vehicle(trip.vehicleId).name} · ${state.vehicle(trip.vehicleId).registration}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${state.member(trip.driverId).name} / ${state.member(trip.attendantId).name}',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppPalette.of(context).muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _readiness(
    BuildContext context,
    int operational,
  ) => _SchoolDashboardCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SchoolDashboardHeading(
          title: 'Fleet readiness',
          subtitle: 'Operationally approved vehicles',
        ),
        const SizedBox(height: 20),
        Center(
          child: SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: state.vehicles.isEmpty
                        ? 0
                        : operational / state.vehicles.length,
                    strokeWidth: 9,
                    backgroundColor: AppPalette.of(context).dangerSurface,
                    valueColor: AlwaysStoppedAnimation(
                      AppPalette.of(context).success,
                    ),
                    semanticsLabel:
                        '$operational of ${state.vehicles.length} vehicles approved',
                  ),
                ),
                Text(
                  '$operational/${state.vehicles.length}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            _SchoolDashboardLegend(
              'Approved $operational',
              AppPalette.of(context).success,
            ),
            _SchoolDashboardLegend(
              'Restricted ${state.vehicles.length - operational}',
              AppPalette.of(context).danger,
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => onNavigate('Fleet & Vehicles'),
            child: const Text('Review fleet'),
          ),
        ),
        const Divider(),
        InkWell(
          onTap: () => onNavigate('Maintenance'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '${state.maintenance.where((record) => !record.complete).length} open maintenance records · View maintenance',
              style: TextStyle(
                fontSize: 11,
                color: AppPalette.of(context).muted,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _announcements(BuildContext context) => _SchoolDashboardCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SchoolDashboardHeading(
          title: 'School announcements',
          subtitle: 'Updates for your parent community',
          action: 'View all',
          onAction: () => onNavigate('Announcements'),
        ),
        if (state.visibleAnnouncements.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('No published announcements.'),
          ),
        for (final announcement in state.visibleAnnouncements.take(2))
          _SchoolDashboardAction(
            icon: Icons.chat_bubble_outline,
            color: AppPalette.of(context).warning,
            title: announcement.title,
            subtitle:
                '${announcement.audience} · ${shortDate(announcement.time)}',
            detail: announcement.status,
            onTap: () => onNavigate('Announcements'),
          ),
      ],
    ),
  );
}

class _SchoolDashboardStat {
  const _SchoolDashboardStat(
    this.label,
    this.value,
    this.subtitle,
    this.icon,
    this.color,
    this.onTap,
  );
  final String label, value, subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _SchoolDashboardCard extends StatelessWidget {
  const _SchoolDashboardCard({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: AppPalette.of(context).border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    ),
  );
}

class _SchoolDashboardHeading extends StatelessWidget {
  const _SchoolDashboardHeading({
    required this.title,
    required this.subtitle,
    this.action,
    this.onAction,
  });
  final String title, subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 5),
      Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: AppPalette.of(context).muted),
      ),
      if (action != null)
        TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            alignment: Alignment.centerLeft,
          ),
          onPressed: onAction,
          child: Text(
            action!,
            style: TextStyle(color: AppPalette.of(context).warning),
          ),
        ),
    ],
  );
}

class _SchoolDashboardAction extends StatelessWidget {
  const _SchoolDashboardAction({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title, subtitle, detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppPalette.of(context).muted,
                  ),
                ),
                const SizedBox(height: 5),
                Text(detail, style: TextStyle(fontSize: 11, color: color)),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right,
            size: 18,
            color: AppPalette.of(context).muted,
          ),
        ],
      ),
    ),
  );
}

class _SchoolDashboardLegend extends StatelessWidget {
  const _SchoolDashboardLegend(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 7, color: color),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          style: TextStyle(fontSize: 11, color: AppPalette.of(context).muted),
        ),
      ),
    ],
  );
}
