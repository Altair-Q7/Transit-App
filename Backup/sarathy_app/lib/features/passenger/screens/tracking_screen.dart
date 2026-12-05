import 'dart:async';
import 'package:flutter/material.dart';
import '../../../data/app_controller.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../../map/widgets/transit_map.dart';
import '../widgets/transit_tiles.dart';

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key, required this.tripId});
  final int tripId;
  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  AppController? _app;
  TransitTrip? _trip;
  TransitRoute? _route;
  String? _error;
  Timer? _timer;
  bool _loading = false;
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
      final trip = await _app!.trip(widget.tripId);
      final route = _route ?? await _app!.route(trip.routeId);
      if (mounted) {
        setState(() {
          _trip = trip;
          _route = route;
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
    final trip = _trip, position = _trip?.position;
    final fresh =
        trip?.active == true &&
        _error == null &&
        !AppScope.of(context).isOffline &&
        position != null &&
        !position.isStale;
    final nextIndex =
        _route?.stops.indexWhere((stop) => stop.id == trip?.nextStop?.id) ?? -1;
    return Scaffold(
      appBar: AppBar(title: const Text('Follow your bus')),
      body: PageBody(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
            children: [
              if (_error != null) ErrorNotice(_error!, onRetry: _load),
              if (trip == null && _error == null)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (trip != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        trip.busRegistration,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    const SizedBox(width: 12),
                    StatusPill(
                      !trip.active
                          ? 'COMPLETED'
                          : fresh
                          ? 'LIVE GPS'
                          : 'LAST KNOWN',
                      color: fresh ? SarathyColors.teal : SarathyColors.muted,
                      icon: fresh
                          ? Icons.sensors_rounded
                          : Icons.access_time_rounded,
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: SizedBox(
                    height: 360,
                    child: TransitMap(
                      stops: _route?.stops ?? [],
                      path: _route?.shape ?? [],
                      vehicle: position?.point,
                      stale: !fresh,
                      followVehicle: true,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              fresh
                                  ? Icons.sensors_rounded
                                  : Icons.info_outline_rounded,
                              color: fresh
                                  ? SarathyColors.teal
                                  : SarathyColors.muted,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                !trip.active
                                    ? 'This trip has finished'
                                    : position == null
                                    ? 'Waiting for the first location'
                                    : fresh
                                    ? 'Your bus is sharing its location'
                                    : 'Location updates are delayed',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          !trip.active
                              ? 'Location sharing has ended for this trip.'
                              : position == null
                              ? 'A marker will appear when a crew GPS update arrives.'
                              : '${fresh ? 'Updated' : 'Last reported'} ${ageLabel(position.capturedAt).toLowerCase()}.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: SarathyColors.muted,
                          ),
                        ),
                        if (fresh && position.speedKmh != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: StatusPill(
                              '${position.speedKmh!.round()} km/h',
                              small: true,
                              icon: Icons.speed_rounded,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (trip.isSample)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: SampleNotice(),
                  ),
                if (trip.nextStop != null) ...[
                  const SectionTitle('Coming up next'),
                  StopTile(trip.nextStop!),
                ],
                if (nextIndex >= 0 && (_route?.stops.length ?? 0) > 1) ...[
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: nextIndex / (_route!.stops.length - 1),
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Stop ${nextIndex + 1} of ${_route!.stops.length} · towards ${trip.destination}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: SarathyColors.muted,
                    ),
                  ),
                ],
                const SectionTitle('Along this route'),
                ...?_route?.stops.map(
                  (stop) => StopTile(stop, showSave: false),
                ),
              ],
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
