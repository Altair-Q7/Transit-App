import 'dart:async';
import 'package:flutter/material.dart';
import '../../../data/app_controller.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../../map/widgets/transit_map.dart';
import 'route_screen.dart';
import 'tracking_screen.dart';

class StopScreen extends StatefulWidget {
  const StopScreen({super.key, required this.stop});
  final TransitStop stop;
  @override
  State<StopScreen> createState() => _StopScreenState();
}

class _StopScreenState extends State<StopScreen> {
  AppController? _app;
  List<Arrival>? _arrivals;
  WalkingRoute? _walk;
  String? _error;
  bool _loading = false;
  Timer? _timer;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_app == null) {
      _app = AppScope.of(context);
      unawaited(_load());
      _timer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => unawaited(_load()),
      );
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final values = await _app!.arrivals(widget.stop.id);
      if (mounted) {
        setState(() {
          _arrivals = values;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final saved = app.savedStops.contains(widget.stop.id);
    final route = app.routes
        .where((r) => r.id == widget.stop.routeId)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('At this stop'),
        actions: [
          IconButton(
            tooltip: saved ? 'Remove saved stop' : 'Save stop',
            onPressed: () => app.toggleSaved(widget.stop.id),
            icon: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: PageBody(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  const StatusPill(
                    'BUS STOP',
                    icon: Icons.location_on_outlined,
                    small: true,
                  ),
                  if (widget.stop.isSample)
                    const StatusPill(
                      'DEMO NETWORK',
                      color: Color(0xffa65a2d),
                      small: true,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                widget.stop.name,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                widget.stop.routeName.replaceFirst('Sample · ', ''),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (widget.stop.distanceKm != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${widget.stop.distanceKm!.toStringAsFixed(1)} km from your selected location',
                    style: const TextStyle(
                      fontSize: 12,
                      color: SarathyColors.teal,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => app.toggleSaved(widget.stop.id),
                    icon: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                    ),
                    label: Text(saved ? 'Saved stop' : 'Save stop'),
                  ),
                  if (app.walkingDirectionsAvailable)
                    ActionButton(
                      label: 'Walk here',
                      icon: Icons.directions_walk_rounded,
                      action: () async {
                        final walk = await app.walkTo(widget.stop.point);
                        if (mounted) setState(() => _walk = walk);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 22),
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(
                  height: 270,
                  child: TransitMap(
                    stops: [widget.stop],
                    center: widget.stop.point,
                    walkingPath: _walk?.points ?? [],
                  ),
                ),
              ),
              if (_walk != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: StatusPill(
                    '${(_walk!.durationSeconds / 60).ceil()} min walk · ${(_walk!.distanceMetres / 1000).toStringAsFixed(1)} km',
                    icon: Icons.directions_walk_rounded,
                  ),
                ),
              const SectionTitle(
                'Next buses',
                subtitle: 'Approximate arrivals from recent crew GPS.',
              ),
              if (_error != null) ErrorNotice(_error!, onRetry: _load),
              if (_arrivals == null && _error == null)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_arrivals?.isEmpty == true)
                const EmptyState(
                  'No approaching active buses for this stop. Check the route or come back in a little while.',
                  title: 'A quieter moment',
                  icon: Icons.directions_bus_outlined,
                ),
              ...?_arrivals?.map(
                (arrival) => _ArrivalCard(
                  arrival: arrival,
                  offline: app.isOffline || _error != null,
                ),
              ),
              if (route != null) ...[
                const SectionTitle('Know your route'),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(18),
                    leading: const Icon(
                      Icons.route_rounded,
                      color: SarathyColors.teal,
                    ),
                    title: Text(route.name.replaceFirst('Sample · ', '')),
                    subtitle: Text(
                      '${route.stops.length} stops · ${route.destination} bound',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RouteScreen(route: route),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              const Text(
                'Traffic, stop delays and GPS conditions can change arrival estimates. An unavailable arrival is never replaced with a made-up time.',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: SarathyColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class _ArrivalCard extends StatelessWidget {
  const _ArrivalCard({required this.arrival, required this.offline});
  final Arrival arrival;
  final bool offline;
  @override
  Widget build(BuildContext context) {
    final fresh = !offline && arrival.fresh && arrival.etaMinutes != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TrackingScreen(tripId: arrival.tripId),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 18,
                  runSpacing: 14,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          arrival.busRegistration,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        StatusPill(
                          fresh
                              ? 'LIVE ESTIMATE'
                              : offline
                              ? 'OFFLINE'
                              : 'UPDATE DELAYED',
                          icon: fresh
                              ? Icons.sensors_rounded
                              : Icons.access_time_rounded,
                          small: true,
                          color: fresh
                              ? SarathyColors.teal
                              : SarathyColors.muted,
                        ),
                      ],
                    ),
                    if (fresh)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            arrival.etaMinutes! < 1
                                ? 'Due'
                                : '${arrival.etaMinutes!.ceil()}',
                            style: TextStyle(
                              fontSize: 38,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.6,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          Text(
                            arrival.etaMinutes! < 1
                                ? 'arriving'
                                : 'min · approx.',
                            style: const TextStyle(
                              fontSize: 11,
                              color: SarathyColors.muted,
                            ),
                          ),
                        ],
                      )
                    else
                      const Text(
                        'Arrival\nunavailable',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: SarathyColors.muted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  arrival.routeName.replaceFirst('Sample · ', ''),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        arrival.capturedAt == null
                            ? 'Waiting for GPS'
                            : ageLabel(arrival.capturedAt),
                        style: const TextStyle(
                          fontSize: 11,
                          color: SarathyColors.muted,
                        ),
                      ),
                    ),
                    const Text(
                      'Follow bus',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: SarathyColors.teal,
                        fontSize: 12,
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
