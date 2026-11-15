import 'dart:async';
import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../../auth/widgets/session_expired.dart';
import '../../map/widgets/transit_map.dart';
import 'incident_screen.dart';

class CrewScreen extends StatefulWidget {
  const CrewScreen({super.key});
  @override
  State<CrewScreen> createState() => _CrewScreenState();
}

class _CrewScreenState extends State<CrewScreen> {
  int? _busId, _routeId;
  Timer? _clock;
  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _logout() async {
    final app = AppScope.of(context);
    if (app.activeTrip != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pause and sign out?'),
          content: const Text(
            'Your trip will stay active. Sign in again to resume sharing or complete it.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep sharing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Pause & sign out'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await app.logout();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _complete() async {
    final app = AppScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Complete this trip?'),
        content: const Text(
          'Location sharing will stop and this bus will leave the active-trip list. Pending locations for this trip will be cleared after completion.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep trip active'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Complete trip'),
          ),
        ],
      ),
    );
    if (confirmed == true) await app.endTrip();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.role != 'crew') return const SessionExpiredScreen(role: 'crew');
    final trip = app.activeTrip;
    final selectedBus = app.vehicles.any((b) => b.id == _busId) ? _busId : null;
    final selectedRoute = app.crewRoutes.any((r) => r.id == _routeId)
        ? _routeId
        : null;
    final route = app.crewRoutes
        .where((r) => r.id == (trip?.routeId ?? selectedRoute))
        .firstOrNull;
    final duration = trip?.startedAt == null
        ? Duration.zero
        : DateTime.now().toUtc().difference(trip!.startedAt!.toUtc());
    final fresh = app.hasFreshUploadedGps;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Crew command'),
        actions: [
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sign out',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: PageBody(
        maxWidth: 900,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(23),
              decoration: BoxDecoration(
                color: SarathyColors.navy,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'THE PEOPLE BEHIND EVERY JOURNEY',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xff96d9d1),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Hello, ${app.crewName.isEmpty ? 'crew' : app.crewName}.',
                    style: const TextStyle(
                      fontSize: 27,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    trip == null
                        ? 'Ready when you are. Let’s get this bus on its way.'
                        : 'You’re helping passengers know what’s coming.',
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Color(0xffc1d4dc),
                    ),
                  ),
                  if (app.demoMode)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: StatusPill(
                        'DEMO CREW',
                        color: SarathyColors.orange,
                        icon: Icons.science_outlined,
                        small: true,
                      ),
                    ),
                ],
              ),
            ),
            if (trip == null) ...[
              const SectionTitle(
                'Set up your journey',
                subtitle: 'Choose a bus and route from your operator’s fleet.',
              ),
              if (app.vehicles.isEmpty || app.crewRoutes.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: EmptyState(
                    'Your operator needs to add an active bus and a route before you can start.',
                    title: 'Your fleet is being prepared',
                    icon: Icons.directions_bus_outlined,
                  ),
                ),
              DropdownButtonFormField<int>(
                key: ValueKey('bus-$selectedBus-${app.vehicles.length}'),
                initialValue: selectedBus,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Bus',
                  prefixIcon: Icon(Icons.directions_bus_outlined),
                ),
                items: app.vehicles
                    .map(
                      (b) => DropdownMenuItem(
                        value: b.id,
                        child: Text(
                          b.registration,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _busId = value),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                key: ValueKey('route-$selectedRoute-${app.crewRoutes.length}'),
                initialValue: selectedRoute,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Route',
                  prefixIcon: Icon(Icons.route_outlined),
                ),
                items: app.crewRoutes
                    .map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(
                          r.name.replaceFirst('Sample · ', ''),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _routeId = value),
              ),
              const SizedBox(height: 22),
              if (selectedBus != null && selectedRoute != null)
                ActionButton(
                  label: 'Start trip',
                  icon: Icons.play_arrow_rounded,
                  action: () => app.startTrip(selectedBus, selectedRoute),
                ),
              const SizedBox(height: 10),
              ActionButton(
                label: 'Refresh fleet',
                icon: Icons.refresh_rounded,
                outlined: true,
                action: app.refreshCrew,
              ),
              const SizedBox(height: 22),
              const Text(
                'Location permission is requested before your trip begins. Passengers receive your bus location only during an active trip while sharing is enabled.',
                style: TextStyle(
                  fontSize: 12,
                  color: SarathyColors.muted,
                  height: 1.55,
                ),
              ),
            ] else ...[
              const SizedBox(height: 22),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              trip.busRegistration,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          StatusPill(
                            app.sharing
                                ? fresh
                                      ? 'LIVE'
                                      : 'WAITING'
                                : 'PAUSED',
                            icon: fresh
                                ? Icons.sensors_rounded
                                : Icons.access_time_rounded,
                            color: fresh
                                ? SarathyColors.teal
                                : SarathyColors.muted,
                            small: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        trip.routeName.replaceFirst('Sample · ', ''),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Divider(
                        color: Theme.of(
                          context,
                        ).colorScheme.outlineVariant.withValues(alpha: .5),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 24,
                        runSpacing: 16,
                        children: [
                          _number(
                            context,
                            '${duration.inMinutes.clamp(0, 9999)}',
                            'minutes on trip',
                          ),
                          _number(
                            context,
                            '${app.uploadedCount}',
                            'uploads this session',
                          ),
                          _number(
                            context,
                            '${app.pendingCount}',
                            'waiting to upload',
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        app.sharing
                            ? fresh
                                  ? 'Your bus location is reaching passengers.'
                                  : 'Sharing is enabled. Waiting for a recent upload.'
                            : 'Sharing is paused. Your trip is still active.',
                        style: const TextStyle(fontSize: 12, height: 1.45),
                      ),
                      if (app.lastUpload != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Last upload: ${ageLabel(app.lastUpload).toLowerCase()}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: SarathyColors.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (app.gpsError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: ErrorNotice(app.gpsError!),
                ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(
                  height: 300,
                  child: TransitMap(
                    stops: route?.stops ?? [],
                    path: route?.shape ?? [],
                    vehicle: app.crewLocation ?? trip.position?.point,
                    stale: !fresh,
                    followVehicle: true,
                  ),
                ),
              ),
              const SectionTitle('Trip controls'),
              Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  ActionButton(
                    label: app.sharing ? 'Pause sharing' : 'Resume sharing',
                    icon: app.sharing
                        ? Icons.pause_rounded
                        : Icons.my_location_rounded,
                    action: app.sharing ? app.stopSharing : app.startSharing,
                  ),
                  ActionButton(
                    label: 'Retry uploads',
                    icon: Icons.sync_rounded,
                    outlined: true,
                    action: app.flushQueue,
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const IncidentScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.report_outlined),
                    label: const Text('Report incident'),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              ActionButton(
                label: 'Complete trip',
                icon: Icons.check_circle_outline_rounded,
                action: _complete,
              ),
              const SizedBox(height: 14),
              const Text(
                'If your connection drops, locations wait safely on this device and upload when the connection returns.',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: SarathyColors.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _number(BuildContext context, String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 3),
      Text(
        label,
        style: const TextStyle(fontSize: 10, color: SarathyColors.muted),
      ),
    ],
  );
  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }
}
