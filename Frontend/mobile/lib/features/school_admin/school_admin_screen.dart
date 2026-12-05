import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../shared/ui.dart';
import '../manager/manager_screens.dart';
import '../manager/monitoring_screen.dart';
import '../trip_roles/route_map.dart';
import '../../shared/workspace_scaffold.dart';
import '../../shared/workspace_scope.dart';

part 'school_people.dart';
part 'school_fleet.dart';
part 'school_communication.dart';
part 'school_dashboard.dart';

const schoolWorkspaceDestinations = <WorkspaceDestination>[
  WorkspaceDestination(
    label: 'Dashboard',
    icon: Icons.dashboard_outlined,
    subtitle: 'Your school transportation, at a glance.',
  ),
  WorkspaceDestination(
    label: 'Students & Parents',
    icon: Icons.people_outline,
    subtitle:
        'Student transport assignments and approved guardian relationships.',
  ),
  WorkspaceDestination(
    label: 'Staff Management',
    icon: Icons.badge_outlined,
    subtitle: 'Manage invitations, staff documents and verification records.',
  ),
  WorkspaceDestination(
    label: 'Fleet & Vehicles',
    icon: Icons.directions_bus_outlined,
    subtitle: 'Your fleet and its operational readiness.',
  ),
  WorkspaceDestination(
    label: 'Routes & Stops',
    icon: Icons.route_outlined,
    subtitle: 'Plan routes, order stops and manage assignments.',
  ),
  WorkspaceDestination(
    label: 'Trip Scheduling',
    icon: Icons.calendar_month_outlined,
    subtitle: 'Plan journeys with the right vehicle and team.',
  ),
  WorkspaceDestination(
    label: 'Trip Monitoring',
    icon: Icons.location_on_outlined,
    subtitle: 'Active trips and last known bus locations.',
  ),
  WorkspaceDestination(
    label: 'Maintenance',
    icon: Icons.build_outlined,
    subtitle: 'Review manual servicing, fuel and inspection records.',
  ),
  WorkspaceDestination(
    label: 'Announcements',
    icon: Icons.campaign_outlined,
    subtitle: 'Keep approved families informed about school transportation.',
  ),
  WorkspaceDestination(
    label: 'Incidents & Reports',
    icon: Icons.report_problem_outlined,
    subtitle: 'Coordinate operational follow-up and parent communication.',
  ),
  WorkspaceDestination(
    label: 'School Settings',
    icon: Icons.settings_outlined,
    subtitle:
        'School profile, administrators, requirements and audit activity.',
  ),
];

class SchoolAdminScreen extends StatefulWidget {
  const SchoolAdminScreen({super.key, required this.state});
  final AppState state;
  @override
  State<SchoolAdminScreen> createState() => _SchoolAdminScreenState();
}

class _SchoolAdminScreenState extends State<SchoolAdminScreen> {
  int _page = 0;

  void _navigate(String label) {
    final index = schoolWorkspaceDestinations.indexWhere(
      (d) => d.label == label,
    );
    if (index >= 0) setState(() => _page = index);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final content = switch (_page) {
        1 => _AdminPeople(state: state),
        2 => _AdminPeople(state: state, staffOnly: true),
        3 => _AdminFleet(state: state),
        4 => _SchoolRoutes(state: state),
        5 => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      openPage(context, _PendingTrips(state: state)),
                  icon: const Icon(Icons.rule_folder_outlined),
                  label: Text(
                    'Pending completion (${state.trips.where((t) => t.status == TripStatus.completionPending).length})',
                  ),
                ),
              ),
            ),
            Expanded(child: ManagerTripsScreen(state: state)),
          ],
        ),
        6 => FleetMonitoringScreen(state: state),
        7 => _SchoolRecords(state: state),
        8 => _SchoolNotices(state: state),
        9 => ManagerIncidentsScreen(state: state),
        10 => _SchoolSettings(state: state),
        _ => _SchoolDashboard(state: state, onNavigate: _navigate),
      };
      return WorkspaceScaffold(
        state: state,
        destinations: schoolWorkspaceDestinations,
        selectedIndex: _page,
        onSelect: (index) => setState(() => _page = index),
        child: content,
      );
    },
  );
}

Widget _tile(
  BuildContext context,
  IconData icon,
  String title,
  String subtitle,
  Widget page,
) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      leading: Icon(icon, color: AppPalette.of(context).warning),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openPage(context, page),
    ),
  ),
);

/// The local invitation reference is visible to the school that created it.
/// Accepting the invitation verifies contact; operational approval is separate.
Widget _invitationReference(
  BuildContext context,
  AppState state,
  String accountId,
) {
  final invitation = state.invitationFor(accountId);
  if (invitation == null || invitation.accepted) return const SizedBox.shrink();
  final colors = AppPalette.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Demo invitation code',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          SelectableText(
            invitation.code,
            style: TextStyle(fontWeight: FontWeight.w600, color: colors.text),
          ),
          const SizedBox(height: 8),
          Text(invitation.email),
          const SizedBox(height: 6),
          Text(
            'Expires ${shortDate(invitation.expiresAt)} at ${timeLabel(invitation.expiresAt)}',
            style: TextStyle(color: colors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            'Local demonstration only. No email has been sent.',
            style: TextStyle(color: colors.muted, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

class _AdminPage extends StatelessWidget {
  const _AdminPage({
    required this.state,
    required this.title,
    required this.builder,
    this.actions,
  });
  final AppState state;
  final String title;
  final List<Widget> Function(BuildContext) builder;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      if (!state.isSchoolAdmin) {
        return Scaffold(
          appBar: AppBar(title: const Text('Sign in required')),
          body: Center(
            child: FilledButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Return to sign in'),
            ),
          ),
        );
      }
      final body = ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (actions != null) Wrap(spacing: 8, children: actions!),
          ...builder(context),
        ],
      );
      if (WorkspacePageScope.embeddedOf(context)) return body;
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: body,
            ),
          ),
        ),
      );
    },
  );
}

Future<void> _result(
  BuildContext context,
  FutureOr<String?> error, {
  String success = 'Saved.',
}) async {
  final result = await error;
  if (context.mounted) showFeedback(context, result ?? success);
}

Future<String?> _ask(
  BuildContext context,
  String title, {
  String initial = '',
  String label = 'Reason or details',
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  // Text field disposal follows the dialog's closing animation.
  await Future<void>.delayed(const Duration(milliseconds: 250));
  controller.dispose();
  return result;
}

Widget _field(
  TextEditingController c,
  String label, {
  TextInputType? keyboard,
  int lines = 1,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 16),
  child: TextField(
    controller: c,
    keyboardType: keyboard,
    maxLines: lines,
    decoration: InputDecoration(labelText: label),
  ),
);
