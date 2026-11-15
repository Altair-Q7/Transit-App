import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../../map/widgets/transit_map.dart';
import '../widgets/network_notice.dart';
import '../widgets/transit_tiles.dart';
import 'search_screen.dart';
import 'stop_screen.dart';
import 'tracking_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, required this.onPlan});
  final VoidCallback onPlan;
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  bool _showMap = true;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final saved = app.stops
        .where((s) => app.savedStops.contains(s.id))
        .take(2)
        .toList();
    final live = app.trips
        .where(
          (t) => !app.isOffline && t.position != null && !t.position!.isStale,
        )
        .length;
    return RefreshIndicator(
      onRefresh: app.refreshHome,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
        children: [
          const NetworkNotice(),
          Container(
            padding: const EdgeInsets.all(23),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [SarathyColors.navy, Color(0xff174c58)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.near_me_outlined,
                      size: 14,
                      color: Color(0xff91d5ce),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        app.userLocation == null
                            ? 'GO SOMEWHERE GOOD'
                            : 'AROUND YOUR LOCATION',
                        style: const TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.7,
                          fontWeight: FontWeight.w800,
                          color: Color(0xff9edbd4),
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.wb_sunny_outlined,
                      color: SarathyColors.orange,
                      size: 24,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Your next bus,\nclearly.',
                  style: TextStyle(
                    fontSize: 34,
                    height: 1.08,
                    letterSpacing: -1.2,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Less waiting. More getting there.',
                  style: TextStyle(fontSize: 13, color: Color(0xffc1d4dc)),
                ),
                const SizedBox(height: 23),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SearchScreen(),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 17,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: SarathyColors.teal,
                            size: 22,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Search stops or destinations',
                              style: TextStyle(
                                color: SarathyColors.navy,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                            color: SarathyColors.teal,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ActionButton(
                label: 'Near me',
                icon: Icons.my_location_rounded,
                action: app.locate,
              ),
              OutlinedButton.icon(
                onPressed: widget.onPlan,
                icon: const Icon(Icons.alt_route_rounded, size: 19),
                label: const Text('Plan a journey'),
              ),
            ],
          ),
          if (app.loading)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          SectionTitle(
            'Your neighbourhood',
            subtitle: app.lastUpdated == null
                ? 'Find a stop and make your next move.'
                : '${ageLabel(app.lastUpdated)} · $live buses with recent GPS',
            action: _showMap ? 'List view' : 'Map view',
            onAction: () => setState(() => _showMap = !_showMap),
          ),
          if (_showMap && app.stops.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                height: 315,
                child: TransitMap(
                  stops: app.stops,
                  vehicles: app.trips,
                  stale: app.isOffline,
                  center: app.userLocation,
                  onStopTap: (stop) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => StopScreen(stop: stop),
                    ),
                  ),
                  onVehicleTap: (trip) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TrackingScreen(tripId: trip.id),
                    ),
                  ),
                ),
              ),
            ),
          if (app.routes.any((r) => r.isSample))
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: SampleNotice(),
            ),
          if (saved.isNotEmpty) ...[
            const SectionTitle(
              'Your everyday stops',
              subtitle: 'The places you keep coming back to.',
            ),
            ...saved.map(StopTile.new),
          ],
          SectionTitle(
            app.userLocation == null ? 'Find your stop' : 'Stops near you',
            subtitle: 'Tap a stop for approaching buses and arrivals.',
          ),
          if (app.stops.isEmpty && !app.loading)
            const EmptyState(
              'No stops are available yet. Pull down to check again.',
              title: 'A quiet stop for now',
              icon: Icons.location_on_outlined,
            ),
          ...app.stops.take(_showMap ? 4 : 10).map(StopTile.new),
          const SectionTitle(
            'On the road',
            subtitle: 'Follow an active trip as new locations arrive.',
          ),
          if (app.trips.isEmpty)
            const EmptyState(
              'Active buses will appear here when a crew starts a trip.',
              title: 'No running buses yet',
              icon: Icons.directions_bus_outlined,
            ),
          ...app.trips.map(TripTile.new),
          const SectionTitle('Explore the network'),
          ...app.routes.map(RouteTile.new),
        ],
      ),
    );
  }
}
