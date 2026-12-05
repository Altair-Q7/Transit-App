import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../screens/stop_screen.dart';
import '../screens/route_screen.dart';
import '../screens/tracking_screen.dart';

class StopTile extends StatelessWidget {
  const StopTile(this.stop, {super.key, this.showSave = true});
  final TransitStop stop;
  final bool showSave;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final saved = app.savedStops.contains(stop.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => StopScreen(stop: stop)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: .4),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.location_on_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stop.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        stop.routeName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      if (stop.distanceKm != null) ...[
                        const SizedBox(height: 7),
                        Text(
                          '${stop.distanceKm!.toStringAsFixed(1)} km away',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (showSave)
                  IconButton(
                    tooltip: saved ? 'Remove saved stop' : 'Save stop',
                    onPressed: () => app.toggleSaved(stop.id),
                    icon: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: saved
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  const Icon(Icons.chevron_right_rounded, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RouteTile extends StatelessWidget {
  const RouteTile(this.route, {super.key});
  final TransitRoute route;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => RouteScreen(route: route)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xffffece1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.route_rounded,
                  color: Color(0xffa65a2d),
                  size: 23,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.name.replaceFirst('Sample · ', ''),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${route.origin} → ${route.destination}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 7,
                      children: [
                        StatusPill(
                          '${route.stops.length} stops',
                          icon: Icons.linear_scale_rounded,
                          small: true,
                        ),
                        if (route.isSample)
                          const StatusPill(
                            'Demo route',
                            color: Color(0xffb16934),
                            small: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
        ),
      ),
    ),
  );
}

class TripTile extends StatelessWidget {
  const TripTile(this.trip, {super.key});
  final TransitTrip trip;
  @override
  Widget build(BuildContext context) {
    final offline = AppScope.of(context).isOffline;
    final position = trip.position;
    final fresh = !offline && position != null && !position.isStale;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TrackingScreen(tripId: trip.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: fresh
                            ? const Color(0xffe2f4ed)
                            : Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.directions_bus_rounded,
                        color: fresh
                            ? SarathyColors.teal
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Text(
                        trip.busRegistration,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    StatusPill(
                      fresh
                          ? 'LIVE'
                          : offline
                          ? 'OFFLINE'
                          : position == null
                          ? 'WAITING'
                          : 'DELAYED',
                      color: fresh ? SarathyColors.teal : SarathyColors.muted,
                      icon: fresh
                          ? Icons.sensors_rounded
                          : Icons.access_time_rounded,
                      small: true,
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Text(
                  trip.routeName.replaceFirst('Sample · ', ''),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 5),
                Text(
                  'Towards ${trip.destination}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        position == null
                            ? 'Waiting for the first location'
                            : '${fresh ? 'Updated' : 'Last seen'} ${ageLabel(position.capturedAt).toLowerCase()}',
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const Text(
                      'Track bus',
                      style: TextStyle(
                        color: SarathyColors.teal,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 15,
                      color: SarathyColors.teal,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
