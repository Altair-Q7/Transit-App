import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/common.dart';
import '../../auth/widgets/session_expired.dart';
import '../../passenger/screens/tracking_screen.dart';
import '../widgets/operator_forms.dart';

/// The operator workspace keeps fleet setup separate from daily service work.
class OperatorScreen extends StatelessWidget {
  const OperatorScreen({super.key});

  void _open(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.role != 'operator') {
      return const SessionExpiredScreen(role: 'operator');
    }
    Future<void> refresh() async {
      try {
        await app.refreshOperator();
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(error.toString())));
        }
      }
    }

    Widget page(List<Widget> children) => RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: children,
      ),
    );

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Operator workspace'),
          actions: [
            IconButton(
              tooltip: 'Refresh fleet',
              onPressed: refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout_rounded),
              onPressed: () async {
                await app.logout();
                if (context.mounted) {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                }
              },
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Buses'),
              Tab(text: 'Routes'),
              Tab(text: 'Crew'),
              Tab(text: 'Incidents'),
            ],
          ),
        ),
        body: PageBody(
          child: Column(
            children: [
              if (app.operatorError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: ErrorNotice(app.operatorError!, onRetry: refresh),
                ),
              Expanded(
                child: TabBarView(
                  children: [
                    page([
                      const SectionTitle(
                        'Your service, at a glance',
                        subtitle:
                            'Pull down to refresh the latest fleet activity.',
                      ),
                      if (app.demoMode) const SampleNotice(),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth > 650 ? 4 : 2;
                          final width =
                              (constraints.maxWidth - 12 * (columns - 1)) /
                              columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final metric in [
                                (
                                  'Buses',
                                  '${app.operatorVehicles.length}',
                                  Icons.directions_bus_outlined,
                                ),
                                (
                                  'Running trips',
                                  '${app.operatorTrips.length}',
                                  Icons.route_outlined,
                                ),
                                (
                                  'Crew members',
                                  '${app.operatorCrew.length}',
                                  Icons.people_outline,
                                ),
                                (
                                  'Open incidents',
                                  '${app.incidents.where((i) => i.workStatus != 'resolved').length}',
                                  Icons.build_outlined,
                                ),
                              ])
                                SizedBox(
                                  width: width,
                                  child: MetricCard(
                                    label: metric.$1,
                                    value: metric.$2,
                                    icon: metric.$3,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SectionTitle(
                        'Running now',
                        subtitle:
                            'Positions depend on crew sharing their location.',
                      ),
                      if (app.operatorTrips.isEmpty)
                        const EmptyState(
                          'Trips appear here when a crew member starts service.',
                          title: 'No running trips',
                          icon: Icons.directions_bus_outlined,
                        ),
                      for (final trip in app.operatorTrips)
                        Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(16),
                            leading: const Icon(Icons.directions_bus_rounded),
                            title: Text(trip.busRegistration),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(trip.routeName),
                                const SizedBox(height: 8),
                                StatusPill(
                                  trip.position == null
                                      ? 'Waiting for GPS'
                                      : trip.position!.isStale
                                      ? 'Position is old'
                                      : 'GPS updating',
                                  small: true,
                                  icon: Icons.circle,
                                ),
                              ],
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () =>
                                _open(context, TrackingScreen(tripId: trip.id)),
                          ),
                        ),
                      const SectionTitle('Set up your fleet'),
                      const Text(
                        'Add buses and routes, then create crew accounts. Crew choose an available bus and route when they start a trip.',
                      ),
                    ]),
                    page([
                      SectionTitle(
                        'Buses',
                        subtitle:
                            'Keep registration, capacity and service status up to date.',
                        action: 'Add bus',
                        onAction: () => _open(context, const BusFormScreen()),
                      ),
                      if (app.operatorVehicles.isEmpty)
                        const EmptyState(
                          'Add your first bus to make it available to your crew.',
                          icon: Icons.directions_bus_outlined,
                        ),
                      for (final bus in app.operatorVehicles)
                        _FleetCard(
                          icon: Icons.directions_bus_outlined,
                          title: bus.registration,
                          subtitle:
                              '${bus.capacity} seats · ${bus.active ? 'In service' : 'Out of service'}',
                          onEdit: () => _open(context, BusFormScreen(bus: bus)),
                        ),
                    ]),
                    page([
                      SectionTitle(
                        'Routes',
                        subtitle:
                            'Each route describes one direction of travel.',
                        action: 'Add route',
                        onAction: () => _open(context, const RouteFormScreen()),
                      ),
                      if (app.operatorRoutes.isEmpty)
                        const EmptyState(
                          'Create a route with at least two ordered stops.',
                          icon: Icons.route_outlined,
                        ),
                      for (final route in app.operatorRoutes)
                        _FleetCard(
                          icon: Icons.route_outlined,
                          title: route.name,
                          subtitle:
                              '${route.origin} → ${route.destination}\n${route.stops.length} stops${app.operatorTrips.any((trip) => trip.routeId == route.id) ? ' · Running trip; edit after completion' : ''}',
                          onEdit:
                              app.operatorTrips.any(
                                (trip) => trip.routeId == route.id,
                              )
                              ? null
                              : () => _open(
                                  context,
                                  RouteFormScreen(route: route),
                                ),
                        ),
                    ]),
                    page([
                      SectionTitle(
                        'Crew',
                        subtitle: 'Crew credentials are private to your fleet.',
                        action: 'Add crew',
                        onAction: () => _open(context, const CrewFormScreen()),
                      ),
                      if (app.operatorCrew.isEmpty)
                        const EmptyState(
                          'Create a crew account so your team can start sharing trips.',
                          icon: Icons.people_outline,
                        ),
                      for (final member in app.operatorCrew)
                        _FleetCard(
                          icon: Icons.badge_outlined,
                          title: member.name,
                          subtitle:
                              '${member.phone} · ${humanize(member.role)}',
                          onEdit: () =>
                              _open(context, CrewFormScreen(member: member)),
                        ),
                    ]),
                    page([
                      const SectionTitle(
                        'Incident work queue',
                        subtitle:
                            'Verify a report to publish a passenger alert. Resolve it when service is restored.',
                      ),
                      if (app.incidents.isEmpty)
                        const EmptyState(
                          'Crew reports will appear here for review.',
                          title: 'No incidents reported',
                          icon: Icons.check_circle_outline,
                        ),
                      for (final incident in app.incidents)
                        _IncidentCard(incident: incident),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FleetCard extends StatelessWidget {
  const _FleetCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onEdit,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onEdit;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(subtitle),
      ),
      trailing: onEdit == null
          ? const Icon(Icons.lock_outline, size: 20)
          : IconButton(
              tooltip: 'Edit $title',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
      onTap: onEdit,
    ),
  );
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({required this.incident});
  final ServiceIncident incident;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${humanize(incident.type)} · ${incident.busRegistration}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(incident.routeName),
            if (incident.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(incident.note),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                StatusPill(
                  incident.verified ? 'Verified' : 'Awaiting review',
                  small: true,
                ),
                StatusPill(humanize(incident.workStatus), small: true),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (!incident.verified && incident.workStatus != 'resolved')
                  ActionButton(
                    label: 'Verify report',
                    icon: Icons.verified_outlined,
                    action: () => app.verifyIncident(incident.id),
                  ),
                if (incident.workStatus == 'reported')
                  ActionButton(
                    label: 'Start work',
                    icon: Icons.build_outlined,
                    outlined: true,
                    action: () =>
                        app.updateIncident(incident.id, 'in_progress'),
                  ),
                if (incident.workStatus != 'resolved')
                  ActionButton(
                    label: 'Resolve',
                    icon: Icons.check_circle_outline,
                    outlined: true,
                    action: () => app.updateIncident(incident.id, 'resolved'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
