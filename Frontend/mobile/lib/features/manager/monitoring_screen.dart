import 'package:flutter/material.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../shared/ui.dart';
import '../trip_roles/route_map.dart';
import 'manager_screens.dart';

/// School/fleet monitoring reuses the existing local location simulation.
/// Crew/parent destinations apply their own narrower assignment scopes.
class FleetMonitoringScreen extends StatefulWidget {
  const FleetMonitoringScreen({super.key, required this.state});
  final AppState state;
  @override
  State<FleetMonitoringScreen> createState() => _FleetMonitoringScreenState();
}

class _FleetMonitoringScreenState extends State<FleetMonitoringScreen> {
  String? _routeId, _tripId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final s = widget.state;
      if (!s.canManageFleet) return const SizedBox();
      final active = s.trips
          .where(
            (t) => t.tracking && (_routeId == null || t.routeId == _routeId),
          )
          .toList();
      final selected =
          active.where((t) => t.id == _tripId).firstOrNull ??
          active.firstOrNull;
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('All routes'),
                selected: _routeId == null,
                onSelected: (_) => setState(() => _routeId = null),
              ),
              for (final route in s.routes)
                ChoiceChip(
                  label: Text(route.code),
                  selected: _routeId == route.id,
                  onSelected: (_) => setState(() => _routeId = route.id),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (selected == null)
            const SurfaceCard(
              child: EmptyState(
                title: 'No active trips on this route',
                message:
                    'Tracking begins only after an eligible driver starts an authorised trip.',
                icon: Icons.location_off_outlined,
              ),
            )
          else ...[
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Your fleet on the move',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.serverMode
                        ? 'Assigned school routes and timestamped driver GPS'
                        : 'Illustrative map · simulated locations · not to scale',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppPalette.of(context).muted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey('${_routeId ?? 'all'}-${selected.id}'),
                    initialValue: selected.id,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Active trip'),
                    items: [
                      for (final trip in active)
                        DropdownMenuItem(
                          value: trip.id,
                          child: Text(
                            '${trip.id} · ${s.vehicle(trip.vehicleId).name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (id) => setState(() => _tripId = id),
                  ),
                  const SizedBox(height: 16),
                  IllustratedRouteMap(
                    tripId: selected.id,
                    height: 230,
                    showBus: true,
                    stale: !s.connected,
                    progress: s.routeProgress(selected.id),
                    label: s.routeForTrip(selected).name.toUpperCase(),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      StatusChip(
                        s.serverMode
                            ? (s.liveTracking[selected.id]?['connection']
                                      ?.toString() ??
                                  'Waiting for GPS')
                            : s.connected
                            ? 'Live simulation'
                            : 'Last known · Offline simulation',
                      ),
                      StatusChip(selected.status.label),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s.serverMode
                        ? s.trackingSummary(selected.id)
                        : 'Last sample: ${timeLabel(s.locationUpdatedAt(selected.id))}\n${s.bufferedLocations(selected.id)} local updates buffered',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppPalette.of(context).muted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!s.serverMode)
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => s.advanceDemoLocation(selected.id),
                          icon: const Icon(Icons.near_me_outlined),
                          label: const Text('Advance simulated location'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => s.setConnected(!s.connected),
                          icon: Icon(
                            s.connected
                                ? Icons.wifi_off_rounded
                                : Icons.wifi_rounded,
                          ),
                          label: Text(
                            s.connected
                                ? 'Simulate offline'
                                : 'Restore demo connection',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
          SectionHeading('Active trips (${active.length})'),
          for (final trip in active)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ManagerTripCard(state: s, trip: trip),
            ),
          const SizedBox(height: 12),
          Text(
            'Location samples are generated locally. This view does not request phone location or contact a map service.',
            style: TextStyle(fontSize: 11, color: AppPalette.of(context).muted),
          ),
        ],
      );
    },
  );
}
