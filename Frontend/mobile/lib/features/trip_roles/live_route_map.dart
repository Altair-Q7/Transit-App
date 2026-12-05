import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:maplibre/maplibre.dart' as ml;
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../core/theme.dart';

/// A real OSM vector basemap; route and location records come from the scoped
/// workspace. No moving marker is invented when the driver has not sent GPS.
class LiveRouteMap extends StatefulWidget {
  const LiveRouteMap({
    super.key,
    required this.state,
    required this.height,
    this.tripId,
    this.routeId,
    this.showBus = false,
  });
  final AppState state;
  final double height;
  final String? tripId, routeId;
  final bool showBus;
  @override
  State<LiveRouteMap> createState() => _LiveRouteMapState();
}

class _LiveRouteMapState extends State<LiveRouteMap> {
  Future<Map<String, dynamic>>? _style;
  bool? _dark;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (_dark != dark) {
      _dark = dark;
      _style = widget.state.api!.request(
        'GET',
        '/maps/style.json?theme=${dark ? 'dark' : 'light'}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state, p = AppPalette.of(context);
    final trip = s.trips.where((t) => t.id == widget.tripId).firstOrNull;
    final route = trip != null
        ? s.routeForTrip(trip)
        : s.routes.where((r) => r.id == widget.routeId).firstOrNull ??
              (widget.routeId == null ? s.routes.firstOrNull : null);
    final tracking = trip == null ? null : s.liveTracking[trip.id];
    final stops = (route?.stops ?? <RouteStop>[])
        .where((a) => a.latitude != null && a.longitude != null)
        .toList();
    final points = stops
        .map((a) => ml.Geographic(lon: a.longitude!, lat: a.latitude!))
        .toList();
    final geometry = tracking?['routeGeometry'] ?? route?.geometry;
    List<ml.Geographic> line = points;
    if (geometry is Map &&
        geometry['type'] == 'LineString' &&
        geometry['coordinates'] is List) {
      line = (geometry['coordinates'] as List)
          .map(
            (v) => ml.Geographic(
              lon: (v[0] as num).toDouble(),
              lat: (v[1] as num).toDouble(),
            ),
          )
          .toList();
    }
    final lat = (tracking?['latitude'] as num?)?.toDouble(),
        lon = (tracking?['longitude'] as num?)?.toDouble();
    final hasBus = widget.showBus && lat != null && lon != null;
    final stale = tracking?['stale'] == true || !s.connected;
    final source = tracking?['source']?.toString();
    final captured = DateTime.tryParse(
      tracking?['capturedAt']?.toString() ?? '',
    )?.toLocal();
    final status = tracking == null
        ? 'Waiting for driver GPS'
        : source == 'demo'
        ? 'Simulated GPS · demo source'
        : stale
        ? 'Last known GPS position'
        : 'GPS position';
    final label = captured == null
        ? status
        : '$status · ${captured.hour.toString().padLeft(2, '0')}:${captured.minute.toString().padLeft(2, '0')}:${captured.second.toString().padLeft(2, '0')}';
    final center = hasBus
        ? ml.Geographic(lon: lon, lat: lat)
        : points.isNotEmpty
        ? points[points.length ~/ 2]
        : const ml.Geographic(lon: 76.34, lat: 10.02);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            Positioned.fill(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _style,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Container(
                      color: p.surfaceMuted,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.map_outlined),
                              const SizedBox(height: 12),
                              Text(
                                'Map unavailable. ${snapshot.error}',
                                textAlign: TextAlign.center,
                              ),
                              TextButton(
                                onPressed: () => setState(
                                  () => _style = s.api!.request(
                                    'GET',
                                    '/maps/style.json?theme=${_dark! ? 'dark' : 'light'}',
                                  ),
                                ),
                                child: const Text('Retry map'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }
                  if (!snapshot.hasData) {
                    return Container(
                      color: p.surfaceMuted,
                      child: const Center(child: CircularProgressIndicator()),
                    );
                  }
                  return ml.MapLibreMap(
                    key: ValueKey(
                      '${_dark}_${route?.id}_${snapshot.data.hashCode}',
                    ),
                    options: ml.MapOptions(
                      initStyle: jsonEncode(snapshot.data),
                      initCenter: center,
                      initZoom: 12.4,
                      minZoom: 3,
                      maxZoom: 19,
                    ),
                    layers: [
                      if (line.length > 1)
                        ml.PolylineLayer(
                          polylines: [
                            ml.Feature(geometry: ml.LineString.from(line)),
                          ],
                          color: const Color(0xffd6a826),
                          width: 6,
                        ),
                      ml.CircleLayer(
                        points: points
                            .map((a) => ml.Feature(geometry: ml.Point(a)))
                            .toList(),
                        color: p.surfaceRaised,
                        strokeColor: const Color(0xffd6a826),
                        strokeWidth: 3,
                        radius: 6,
                      ),
                    ],
                    children: [
                      ml.WidgetLayer(
                        markers: [
                          for (final (index, point) in points.indexed)
                            ml.Marker(
                              point: point,
                              size: const Size(26, 26),
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: p.surfaceRaised,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xffd6a826),
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    color: p.text,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          if (hasBus)
                            ml.Marker(
                              point: ml.Geographic(lon: lon, lat: lat),
                              size: const Size(42, 42),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: stale
                                      ? p.surfaceRaised
                                      : const Color(0xffe6b526),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.text, width: 2),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.directions_bus_rounded,
                                  color: stale
                                      ? p.text
                                      : const Color(0xff202321),
                                  size: 24,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const ml.SourceAttribution(
                        alignment: Alignment.bottomRight,
                        keepExpanded: true,
                        padding: EdgeInsets.only(right: 5, bottom: 2),
                      ),
                    ],
                  );
                },
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceRaised,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        route?.name ?? 'School routes',
                        style: TextStyle(
                          color: p.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                      if (widget.showBus)
                        Text(
                          label,
                          style: TextStyle(
                            color: stale ? p.warning : p.muted,
                            fontSize: 10,
                          ),
                        ),
                      if (geometry == null && points.length > 1)
                        Text(
                          'Stop connection · road route unavailable',
                          style: TextStyle(color: p.muted, fontSize: 9),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (s.role == UserRole.driver &&
                trip?.tracking == true &&
                s.gps?.collecting != true)
              Positioned(
                left: 12,
                bottom: 38,
                child: FilledButton.icon(
                  onPressed: () async {
                    final error = await s.enableDriverTracking(trip!.id);
                    if (context.mounted && error != null) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(error)));
                    }
                  },
                  icon: const Icon(Icons.my_location, size: 17),
                  label: const Text('Enable trip GPS'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
