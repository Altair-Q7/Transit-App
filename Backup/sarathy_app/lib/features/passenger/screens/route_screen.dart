import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../../map/widgets/transit_map.dart';
import '../widgets/transit_tiles.dart';
import 'stop_screen.dart';

class RouteScreen extends StatelessWidget {
  const RouteScreen({super.key, required this.route});
  final TransitRoute route;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final current =
        app.routes.where((r) => r.id == route.id).firstOrNull ?? route;
    final trips = app.trips
        .where((trip) => trip.routeId == current.id)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Route details')),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
          children: [
            StatusPill(
              '${current.stops.length} STOPS · ONE DIRECTION',
              small: true,
              icon: Icons.route_rounded,
            ),
            const SizedBox(height: 16),
            Text(
              current.name.replaceFirst('Sample · ', ''),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 10),
            Text(
              '${current.origin} → ${current.destination}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 22),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                height: 320,
                child: TransitMap(
                  stops: current.stops,
                  path: current.shape,
                  vehicles: trips,
                  onStopTap: (stop) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => StopScreen(stop: stop),
                    ),
                  ),
                ),
              ),
            ),
            if (current.isSample)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: SampleNotice(),
              ),
            const SectionTitle('Buses on this route'),
            if (trips.isEmpty)
              const EmptyState(
                'An active bus will appear here when a crew starts this route.',
                title: 'No running bus yet',
                icon: Icons.directions_bus_outlined,
              ),
            ...trips.map(TripTile.new),
            const SectionTitle(
              'Every stop along the way',
              subtitle: 'Listed in the direction this route travels.',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  children: [
                    for (var i = 0; i < current.stops.length; i++)
                      _RouteStop(
                        stop: current.stops[i],
                        index: i,
                        last: i == current.stops.length - 1,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteStop extends StatelessWidget {
  const _RouteStop({
    required this.stop,
    required this.index,
    required this.last,
  });
  final TransitStop stop;
  final int index;
  final bool last;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => StopScreen(stop: stop))),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 56,
            child: Column(
              children: [
                if (index > 0)
                  Container(
                    width: 2,
                    height: 12,
                    color: SarathyColors.teal.withValues(alpha: .3),
                  )
                else
                  const SizedBox(height: 12),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: index == 0 || last
                        ? SarathyColors.teal
                        : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: SarathyColors.teal, width: 2),
                  ),
                  child: index == 0 || last
                      ? const Icon(Icons.circle, color: Colors.white, size: 7)
                      : null,
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: last
                        ? Colors.transparent
                        : SarathyColors.teal.withValues(alpha: .3),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 10, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stop.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    index == 0
                        ? 'Starting stop'
                        : last
                        ? 'Final stop'
                        : 'Stop ${index + 1}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: SarathyColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.chevron_right_rounded, size: 20),
          ),
        ],
      ),
    ),
  );
}
