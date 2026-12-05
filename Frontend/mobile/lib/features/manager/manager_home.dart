part of 'manager_screens.dart';

class FleetManagerHomeScreen extends StatefulWidget {
  const FleetManagerHomeScreen({super.key, required this.state});
  final AppState state;
  @override
  State<FleetManagerHomeScreen> createState() => _FleetManagerHomeScreenState();
}

class _FleetManagerHomeScreenState extends State<FleetManagerHomeScreen> {
  int _page = 0;
  static const _destinations = [
    WorkspaceDestination(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      subtitle: 'Your school transportation, at a glance.',
    ),
    WorkspaceDestination(
      label: 'Fleet & Vehicles',
      icon: Icons.directions_bus_outlined,
      subtitle: 'Fleet records and operational readiness.',
    ),
    WorkspaceDestination(
      label: 'Routes & Stops',
      icon: Icons.route_outlined,
      subtitle: 'School routes, ordered stops and planned times.',
    ),
    WorkspaceDestination(
      label: 'Trip Scheduling',
      icon: Icons.calendar_month_outlined,
      subtitle: 'Plan journeys with an eligible vehicle and team.',
    ),
    WorkspaceDestination(
      label: 'Trip Monitoring',
      icon: Icons.map_outlined,
      subtitle: 'Active trips and last known simulated bus locations.',
    ),
    WorkspaceDestination(
      label: 'Maintenance',
      icon: Icons.build_outlined,
      subtitle: 'Manual servicing, fuel, odometer and inspection records.',
    ),
    WorkspaceDestination(
      label: 'Announcements',
      icon: Icons.campaign_outlined,
      subtitle: 'Transportation notices published by your school.',
    ),
    WorkspaceDestination(
      label: 'Incidents & Reports',
      icon: Icons.report_problem_outlined,
      subtitle: 'Coordinate operational updates and follow-up.',
    ),
    WorkspaceDestination(
      label: 'Documents & Compliance',
      icon: Icons.description_outlined,
      subtitle: 'Document expiry, renewal and verification records.',
    ),
    WorkspaceDestination(
      label: 'Staff Directory',
      icon: Icons.people_outline,
      subtitle: 'Read-only staff eligibility and vehicle associations.',
    ),
  ];

  void _select(int index) => setState(() => _page = index);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      return WorkspaceScaffold(
        state: state,
        destinations: _destinations,
        selectedIndex: _page,
        onSelect: _select,
        child: switch (_page) {
          1 => FleetScreen(state: state),
          2 => RoutesScreen(state: state),
          3 => ManagerTripsScreen(state: state),
          4 => FleetMonitoringScreen(state: state),
          5 => MaintenanceScreen(state: state),
          6 => AnnouncementsScreen(state: state),
          7 => ManagerIncidentsScreen(state: state),
          8 => DocumentsScreen(state: state),
          9 => StaffScreen(state: state),
          _ => _dashboard(context),
        },
      );
    },
  );

  Widget _dashboard(BuildContext context) {
    final state = widget.state;
    final todaysTrips =
        state.trips
            .where((trip) => DateUtils.isSameDay(trip.startTime, state.today))
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final operational = state.vehicles.where((v) => v.eligible).length;
    final activeTrips = state.trips.where((trip) => trip.tracking).toList();
    final restricted = state.vehicles.where((v) => !v.eligible).toList();
    final openIncidents = state.incidents.where((i) => !i.resolved).length;
    final current = activeTrips.firstOrNull;
    final stats = [
      (
        'Operational buses',
        '$operational',
        Icons.directions_bus_outlined,
        AppPalette.of(context).warning,
        1,
      ),
      (
        'Active trips',
        '${activeTrips.length}',
        Icons.route_outlined,
        AppPalette.of(context).info,
        4,
      ),
      (
        'Registered vehicles',
        '${state.vehicles.length}',
        Icons.fact_check_outlined,
        AppPalette.of(context).success,
        1,
      ),
      (
        'Needs attention',
        '${restricted.length + openIncidents}',
        Icons.report_problem_outlined,
        AppPalette.of(context).danger,
        8,
      ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Text(
          shortDate(state.today).toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            color: AppPalette.of(context).muted,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Good morning, ${state.profileName.split(' ').first}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'Keep every journey ready for a safe school day.',
          style: TextStyle(color: AppPalette.of(context).muted),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final columns = scale > 1.6 || constraints.maxWidth < 300
                ? 1
                : constraints.maxWidth >= 760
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
                    child: SurfaceCard(
                      onTap: () => _select(stat.$5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(stat.$3, color: stat.$4, size: 24),
                          const SizedBox(height: 12),
                          Text(
                            stat.$2,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            stat.$1,
                            style: TextStyle(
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
        ),
        const SectionHeading('Your fleet on the move'),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${activeTrips.length} active ${activeTrips.length == 1 ? 'trip' : 'trips'}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              IllustratedRouteMap(
                tripId: current?.id,
                height: 230,
                showBus: current != null,
                stale: !state.connected,
                progress: current == null ? 0 : state.routeProgress(current.id),
                label: 'ILLUSTRATIVE MAP · SIMULATED LOCATION',
                interactive: false,
              ),
              const SizedBox(height: 12),
              Text(
                state.serverMode
                    ? 'OpenStreetMap · Driver GPS during active trips'
                    : 'Local demonstration · no device GPS or external maps.',
                style: TextStyle(
                  color: AppPalette.of(context).muted,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => _select(4),
                child: const Text('View monitoring'),
              ),
            ],
          ),
        ),
        const SectionHeading('Needs your attention'),
        if (restricted.isEmpty && openIncidents == 0)
          const SurfaceCard(
            child: Text('No operational concerns in this view.'),
          ),
        for (final vehicle in restricted)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _attention(
              context,
              Icons.shield_outlined,
              '${vehicle.name} requires school review',
              '${vehicle.registration} · ${vehicle.status}',
              () => openPage(
                context,
                VehicleDetailScreen(state: state, vehicleId: vehicle.id),
              ),
              color: AppPalette.of(context).danger,
            ),
          ),
        if (openIncidents > 0)
          _attention(
            context,
            Icons.report_problem_outlined,
            '$openIncidents open ${openIncidents == 1 ? 'incident' : 'incidents'}',
            'Review operational reports and recorded parent updates.',
            () => _select(7),
            color: AppPalette.of(context).info,
          ),
        const SectionHeading('Today’s trips'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () => openPage(context, TripFormScreen(state: state)),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Create trip'),
            ),
            OutlinedButton(
              onPressed: () => _select(3),
              child: const Text('View all trips'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (todaysTrips.isEmpty)
          const EmptyState(
            title: 'No trips scheduled today',
            message: 'Create a compliant assignment to plan the next journey.',
          ),
        for (final trip in todaysTrips)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ManagerTripCard(state: state, trip: trip),
          ),
        const SectionHeading('Fleet readiness'),
        SurfaceCard(
          onTap: () => _select(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$operational of ${state.vehicles.length} vehicles operational',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: state.vehicles.isEmpty
                    ? 0
                    : operational / state.vehicles.length,
                backgroundColor: AppPalette.of(context).dangerSurface,
                color: AppPalette.of(context).success,
                borderRadius: BorderRadius.circular(8),
                minHeight: 8,
              ),
              const SizedBox(height: 12),
              Text(
                'Review documents and maintenance before assignment.',
                style: TextStyle(color: AppPalette.of(context).muted),
              ),
            ],
          ),
        ),
        const SectionHeading('School announcements'),
        if (state.visibleAnnouncements.isEmpty)
          const SurfaceCard(child: Text('No published school announcements.')),
        for (final announcement in state.visibleAnnouncements.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SurfaceCard(
              onTap: () => _select(6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    announcement.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${announcement.audience} · ${shortDate(announcement.time)}',
                    style: TextStyle(
                      color: AppPalette.of(context).muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _attention(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap, {
    required Color color,
  }) => SurfaceCard(
    onTap: onTap,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: TextStyle(color: AppPalette.of(context).muted),
              ),
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: AppPalette.of(context).muted),
      ],
    ),
  );
}
