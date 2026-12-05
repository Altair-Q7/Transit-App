import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config.dart';
import '../../../data/models.dart';

/// Shared real map. Only backend/device observations become vehicle markers.
/// GeoJSON uses [longitude, latitude]; widgets use named GeoPoint fields.
class TransitMap extends StatefulWidget {
  const TransitMap({
    super.key,
    this.stops = const [],
    this.path = const [],
    this.walkingPath = const [],
    this.vehicles = const [],
    this.vehicle,
    this.stale = false,
    this.center,
    this.onStopTap,
    this.onVehicleTap,
    this.followVehicle = false,
  });

  final List<TransitStop> stops;
  final List<GeoPoint> path, walkingPath;
  final List<TransitTrip> vehicles;
  final GeoPoint? vehicle, center;
  final bool stale, followVehicle;
  final ValueChanged<TransitStop>? onStopTap;
  final ValueChanged<TransitTrip>? onVehicleTap;

  @override
  State<TransitMap> createState() => _TransitMapState();
}

class _TransitMapState extends State<TransitMap> {
  MapLibreMapController? _map;
  Timer? _timeout;
  bool _ready = false, _updating = false, _dirty = false;
  String? _error;
  int _attempt = 0;
  bool _following = false;

  bool get _supported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _following = widget.followVehicle;
    _startTimeout();
  }

  void _startTimeout() {
    _timeout?.cancel();
    if (!_supported) return;
    _timeout = Timer(const Duration(seconds: 30), () {
      if (mounted && !_ready) {
        setState(
          () => _error =
              'The map is taking longer to load. You can still use the stop list.',
        );
      }
    });
  }

  bool _samePoint(GeoPoint? a, GeoPoint? b) =>
      a?.latitude == b?.latitude && a?.longitude == b?.longitude;

  @override
  void didUpdateWidget(TransitMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    unawaited(_update());
    if (oldWidget.followVehicle != widget.followVehicle) {
      _following = widget.followVehicle;
    }
    if (!_ready) return;
    final firstVehicle = oldWidget.vehicle == null && widget.vehicle != null;
    final firstStops = oldWidget.stops.isEmpty && widget.stops.isNotEmpty;
    final newCenter = !_samePoint(oldWidget.center, widget.center);
    final newWalk =
        oldWidget.walkingPath.isEmpty && widget.walkingPath.isNotEmpty;
    if (firstVehicle || firstStops || newCenter || newWalk) {
      unawaited(_fit());
    } else if (_following &&
        !_samePoint(oldWidget.vehicle, widget.vehicle) &&
        widget.vehicle != null) {
      unawaited(_follow());
    }
  }

  Map<String, dynamic> _collection(Iterable<Map<String, dynamic>> features) => {
    'type': 'FeatureCollection',
    'features': features.toList(),
  };

  Map<String, dynamic> _line(List<GeoPoint> points) => _collection([
    if (points.length >= 2)
      {
        'type': 'Feature',
        'geometry': {
          'type': 'LineString',
          'coordinates': points.map((p) => p.coordinates).toList(),
        },
        'properties': <String, dynamic>{},
      },
  ]);

  Map<String, dynamic> get _stops => _collection(
    widget.stops.map(
      (stop) => {
        'type': 'Feature',
        'id': 'stop-${stop.id}',
        'geometry': {'type': 'Point', 'coordinates': stop.point.coordinates},
        'properties': {'stop_id': stop.id, 'name': stop.name},
      },
    ),
  );

  Map<String, dynamic> get _vehicles => _collection([
    for (final trip in widget.vehicles)
      if (trip.active && trip.position != null)
        {
          'type': 'Feature',
          'id': 'trip-${trip.id}',
          'geometry': {
            'type': 'Point',
            'coordinates': trip.position!.point.coordinates,
          },
          'properties': {
            'trip_id': trip.id,
            'stale': widget.stale || trip.position!.isStale,
            'label': trip.busRegistration,
          },
        },
    if (widget.vehicle != null)
      {
        'type': 'Feature',
        'id': 'selected-vehicle',
        'geometry': {
          'type': 'Point',
          'coordinates': widget.vehicle!.coordinates,
        },
        'properties': {'stale': widget.stale, 'label': 'Selected bus'},
      },
  ]);

  Future<void> _loaded(int attempt) async {
    final map = _map;
    if (map == null || attempt != _attempt) return;
    try {
      await map.addGeoJsonSource('sarathy-route', _line(widget.path));
      await map.addLineLayer(
        'sarathy-route',
        'sarathy-route-line',
        const LineLayerProperties(
          lineColor: '#087F80',
          lineWidth: 5,
          lineOpacity: 0.85,
        ),
      );
      await map.addGeoJsonSource('sarathy-walk', _line(widget.walkingPath));
      await map.addLineLayer(
        'sarathy-walk',
        'sarathy-walk-line',
        const LineLayerProperties(
          lineColor: '#0D9488',
          lineWidth: 4,
          lineDasharray: [2, 1],
        ),
      );
      await map.addGeoJsonSource('sarathy-stops', _stops);
      await map.addCircleLayer(
        'sarathy-stops',
        'sarathy-stop-points',
        const CircleLayerProperties(
          circleColor: '#ffffff',
          circleRadius: 6,
          circleStrokeColor: '#087F80',
          circleStrokeWidth: 3,
        ),
      );
      await map.addGeoJsonSource('sarathy-vehicles', _vehicles);
      await map.addCircleLayer(
        'sarathy-vehicles',
        'sarathy-bus-points',
        const CircleLayerProperties(
          circleColor: [
            'case',
            ['get', 'stale'],
            '#94A3B8',
            '#FF9563',
          ],
          circleRadius: 10,
          circleStrokeColor: '#ffffff',
          circleStrokeWidth: 3,
        ),
      );
      if (!mounted || attempt != _attempt || map != _map) return;
      _timeout?.cancel();
      setState(() {
        _ready = true;
        _error = null;
      });
      await _fit();
      await _update();
    } catch (_) {
      if (mounted && attempt == _attempt) {
        setState(
          () => _error =
              'Map details could not load. The stop list is still available.',
        );
      }
    }
  }

  Future<void> _update() async {
    if (!_ready || _map == null) return;
    if (_updating) {
      _dirty = true;
      return;
    }
    final map = _map!;
    final attempt = _attempt;
    _updating = true;
    try {
      await map.setGeoJsonSource('sarathy-route', _line(widget.path));
      await map.setGeoJsonSource('sarathy-walk', _line(widget.walkingPath));
      await map.setGeoJsonSource('sarathy-stops', _stops);
      await map.setGeoJsonSource('sarathy-vehicles', _vehicles);
      if (mounted && attempt == _attempt && _error != null) {
        setState(() => _error = null);
      }
    } catch (_) {
      if (mounted && attempt == _attempt) {
        setState(
          () => _error = 'Map updates paused. Try again or use the list.',
        );
      }
    } finally {
      _updating = false;
      if (_dirty && mounted) {
        _dirty = false;
        unawaited(_update());
      }
    }
  }

  Future<void> _follow() async {
    final point = widget.vehicle;
    if (!_ready || _map == null || point == null) return;
    try {
      await _map!.animateCamera(
        CameraUpdate.newLatLng(LatLng(point.latitude, point.longitude)),
      );
    } catch (_) {
      /* The view may be closing while a position arrives. */
    }
  }

  Future<void> _fit() async {
    final map = _map;
    if (!_ready || map == null) return;
    final points = [
      ...widget.path,
      ...widget.walkingPath,
      ...widget.stops.map((s) => s.point),
      ...widget.vehicles
          .where((t) => t.active && t.position != null)
          .map((t) => t.position!.point),
      ?widget.vehicle,
      ?widget.center,
    ];
    if (points.isEmpty) return;
    try {
      final south = points.map((p) => p.latitude).reduce(min);
      final north = points.map((p) => p.latitude).reduce(max);
      final west = points.map((p) => p.longitude).reduce(min);
      final east = points.map((p) => p.longitude).reduce(max);
      if (north - south < 0.0002 && east - west < 0.0002) {
        await map.animateCamera(
          CameraUpdate.newLatLngZoom(LatLng(south, west), 14),
        );
      } else {
        await map.animateCamera(
          CameraUpdate.newLatLngBounds(
            LatLngBounds(
              southwest: LatLng(south, west),
              northeast: LatLng(north + 0.0001, east + 0.0001),
            ),
            left: 36,
            top: 42,
            right: 36,
            bottom: 42,
          ),
        );
      }
    } catch (_) {
      /* Camera work can finish after a route is popped. */
    }
  }

  Future<void> _tap(Point<double> point) async {
    final map = _map;
    if (!_ready ||
        map == null ||
        (widget.onStopTap == null && widget.onVehicleTap == null)) {
      return;
    }
    try {
      final features = await map.queryRenderedFeatures(point, [
        'sarathy-bus-points',
        'sarathy-stop-points',
      ], null);
      if (!mounted) return;
      for (final feature in features) {
        if (feature is! Map || feature['properties'] is! Map) continue;
        final properties = feature['properties'] as Map;
        final tripId = properties['trip_id'];
        if (tripId != null && widget.onVehicleTap != null) {
          final trip = widget.vehicles
              .where((t) => t.id.toString() == tripId.toString())
              .firstOrNull;
          if (trip != null) {
            widget.onVehicleTap!(trip);
            return;
          }
        }
        final stopId = properties['stop_id'];
        if (stopId != null && widget.onStopTap != null) {
          final stop = widget.stops
              .where((s) => s.id.toString() == stopId.toString())
              .firstOrNull;
          if (stop != null) {
            widget.onStopTap!(stop);
            return;
          }
        }
      }
    } catch (_) {
      /* List navigation remains available when feature queries fail. */
    }
  }

  void _retry() {
    setState(() {
      _attempt++;
      _ready = false;
      _map = null;
      _error = null;
    });
    _startTimeout();
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Use the stop list on this device. Interactive maps are available on Android, iPhone and the web.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final center =
        widget.center ??
        widget.vehicle ??
        (widget.stops.isNotEmpty
            ? widget.stops.first.point
            : const GeoPoint(10.06, 76.33));
    final attempt = _attempt;
    return Column(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                MapLibreMap(
                  key: ValueKey(attempt),
                  styleString: AppConfig.mapStyleUrl,
                  initialCameraPosition: CameraPosition(
                    target: LatLng(center.latitude, center.longitude),
                    zoom: 12,
                  ),
                  onMapCreated: (map) => _map = map,
                  onStyleLoadedCallback: () => unawaited(_loaded(attempt)),
                  onMapClick: (point, _) => unawaited(_tap(point)),
                  onCameraMoveStarted: (reason) {
                    if (reason == CameraMoveReason.gesture &&
                        _following &&
                        mounted) {
                      setState(() => _following = false);
                    }
                  },
                  compassEnabled: true,
                  attributionEnabled: true,
                ),
                if (!_ready && _error == null)
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                if (_error != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 40,
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      elevation: 4,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, textAlign: TextAlign.center),
                            TextButton.icon(
                              onPressed: _retry,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry map'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: IconButton.filledTonal(
                    onPressed: _ready
                        ? () {
                            setState(() => _following = false);
                            unawaited(_fit());
                          }
                        : null,
                    tooltip: 'Show full route',
                    icon: const Icon(Icons.center_focus_strong),
                  ),
                ),
                if (widget.followVehicle && widget.vehicle != null)
                  Positioned(
                    top: 64,
                    right: 12,
                    child: IconButton.filledTonal(
                      onPressed: !_ready
                          ? null
                          : () {
                              setState(() => _following = true);
                              unawaited(_follow());
                            },
                      tooltip: _following ? 'Following bus' : 'Follow bus',
                      icon: Icon(
                        _following ? Icons.gps_fixed : Icons.gps_not_fixed,
                      ),
                    ),
                  ),
                if (widget.vehicles.isNotEmpty || widget.vehicle != null)
                  const Positioned(
                    top: 12,
                    left: 12,
                    right: 72,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: IgnorePointer(
                        child: Chip(
                          avatar: Icon(Icons.directions_bus, size: 16),
                          label: Text(
                            'Bus positions',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            _credit(
              '© OpenStreetMap',
              'https://www.openstreetmap.org/copyright',
            ),
            _credit('© OpenMapTiles', 'https://openmaptiles.org/'),
            _credit(
              AppConfig.mapKey.isEmpty ? 'OpenFreeMap' : 'Geoapify',
              AppConfig.mapKey.isEmpty
                  ? 'https://openfreemap.org/'
                  : 'https://www.geoapify.com/',
            ),
          ],
        ),
      ],
    );
  }

  Widget _credit(String label, String url) => TextButton(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      minimumSize: const Size(0, 32),
    ),
    onPressed: () =>
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    child: Text(label, style: const TextStyle(fontSize: 10)),
  );

  @override
  void dispose() {
    _timeout?.cancel();
    _map = null;
    super.dispose();
  }
}
