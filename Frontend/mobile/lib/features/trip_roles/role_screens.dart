import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../shared/common_screens.dart';
import '../../shared/workspace_scaffold.dart';
import '../../shared/workspace_scope.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import 'route_map.dart';

part 'role_components.dart';
part 'staff_screens.dart';
part 'parent_screens.dart';

class DriverHomeScreen extends StatelessWidget {
  const DriverHomeScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) =>
      _RoleShell(state: state, role: UserRole.driver);
}

class AttendantHomeScreen extends StatelessWidget {
  const AttendantHomeScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) =>
      _RoleShell(state: state, role: UserRole.attendant);
}

class ParentHomeScreen extends StatelessWidget {
  const ParentHomeScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) =>
      _RoleShell(state: state, role: UserRole.parent);
}

class _RoleShell extends StatefulWidget {
  const _RoleShell({required this.state, required this.role});
  final AppState state;
  final UserRole role;
  @override
  State<_RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<_RoleShell> {
  Timer? _locationTimer;

  @override
  void initState() {
    super.initState();
    _locationTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      for (final trip in widget.state.ownTrips.where((trip) => trip.tracking)) {
        widget.state.advanceDemoLocation(trip.id);
      }
    });
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  int _tab = 0;
  bool get parent => widget.role == UserRole.parent;
  bool get driver => widget.role == UserRole.driver;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final destinations = <WorkspaceDestination>[
        const WorkspaceDestination(
          label: 'Dashboard',
          icon: Icons.dashboard_outlined,
          subtitle: 'Your school transportation, at a glance.',
        ),
        WorkspaceDestination(
          label: parent ? 'Trip History' : 'My Trips',
          icon: Icons.calendar_month_outlined,
          subtitle: parent
              ? 'Journeys for your school-approved children.'
              : 'Your assigned journeys and independent confirmations.',
        ),
        if (parent || driver)
          const WorkspaceDestination(
            label: 'Trip Monitoring',
            icon: Icons.location_on_outlined,
            subtitle: 'Assigned trip information and simulated bus locations.',
          ),
        WorkspaceDestination(
          label: parent
              ? 'My Children'
              : driver
              ? 'My Vehicle'
              : 'Safety & Care',
          icon: parent
              ? Icons.family_restroom_outlined
              : driver
              ? Icons.directions_bus_outlined
              : Icons.health_and_safety_outlined,
          subtitle: parent
              ? 'School-approved relationships and transport assignments.'
              : driver
              ? 'Your assigned vehicle and manual operational records.'
              : 'Operational care and safety information for your trips.',
        ),
        const WorkspaceDestination(
          label: 'Announcements',
          icon: Icons.campaign_outlined,
          subtitle: 'Transportation notices from your school.',
        ),
        if (!parent)
          const WorkspaceDestination(
            label: 'Incidents & Reports',
            icon: Icons.report_problem_outlined,
            subtitle: 'Updates and recorded concerns for your assigned trips.',
          ),
      ];
      final label = destinations[_tab].label;
      final content = switch (label) {
        'Dashboard' =>
          parent
              ? _ParentDashboard(state: state)
              : _StaffDashboard(
                  state: state,
                  role: widget.role,
                  onTrips: () => setState(() => _tab = 1),
                ),
        'Trip History' => _ParentHistory(state: state),
        'My Trips' => _TripList(state: state, role: widget.role),
        'Trip Monitoring' =>
          parent
              ? _ParentTracking(state: state)
              : _DriverMonitoring(state: state),
        'My Children' => _ChildrenPanel(state: state),
        'My Vehicle' => _DriverVehicle(state: state),
        'Safety & Care' => _SafetyCare(state: state),
        'Announcements' => AnnouncementsScreen(state: state),
        'Incidents & Reports' => _IncidentPage(state: state),
        _ => const SizedBox.shrink(),
      };
      return WorkspaceScaffold(
        state: state,
        destinations: destinations,
        selectedIndex: _tab,
        onSelect: (index) => setState(() => _tab = index),
        child: KeyedSubtree(
          key: ValueKey('role-workspace-$label'),
          child: content,
        ),
      );
    },
  );
}

/// Location is only a local illustration of the driver's own active assignment.
/// Attendants deliberately have no monitoring destination.
class _DriverMonitoring extends StatelessWidget {
  const _DriverMonitoring({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final active = state.ownTrips.where((trip) => trip.tracking).toList();
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        if (active.isEmpty)
          const _Empty(
            'No active assigned trip',
            'The local bus position appears only while your authorised trip is active. Open My Trips to review your next assignment.',
            icon: Icons.location_off_outlined,
          ),
        for (final trip in active) ...[
          _TripCard(
            state: state,
            trip: trip,
            onTap: () => _open(
              context,
              _TripDetails(
                state: state,
                tripId: trip.id,
                role: UserRole.driver,
              ),
            ),
          ),
          IllustratedRouteMap(
            tripId: trip.id,
            height: 300,
            showBus: true,
            stale: !state.connected,
            progress: state.routeProgress(trip.id),
            label: state.connected
                ? 'SIMULATED BUS POSITION · LOCAL DEMO'
                : 'LAST KNOWN POSITION · DEMO OFFLINE',
          ),
          const SizedBox(height: 16),
          _Info(
            state.serverMode
                ? state.trackingDescription
                : '${state.connected ? "Local simulation" : "Last known sample"} · ${_time(state.locationUpdatedAt(trip.id))}. No device GPS or external map is connected.',
            icon: state.connected ? Icons.location_on_outlined : Icons.wifi_off,
          ),
          const SizedBox(height: 16),
          _Panel(child: _StopTimeline(route: state.routeForTrip(trip))),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}
