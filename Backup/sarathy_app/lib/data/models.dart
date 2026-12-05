/// Transport models mirror backend JSON. No widgets or network calls live here.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude, longitude;
  List<double> get coordinates => [longitude, latitude];
  static GeoPoint fromCoordinates(dynamic p) =>
      GeoPoint((p[1] as num).toDouble(), (p[0] as num).toDouble());
}

class TransitStop {
  TransitStop.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      name = json['name'] as String,
      routeId = json['route_id'] as int,
      routeName = json['route_name'] as String? ?? '',
      sequence = json['sequence'] as int,
      point = GeoPoint(
        (json['latitude'] as num).toDouble(),
        (json['longitude'] as num).toDouble(),
      ),
      distanceKm = (json['distance_km'] as num?)?.toDouble(),
      isSample = json['is_sample'] == true;
  final int id, routeId, sequence;
  final String name, routeName;
  final GeoPoint point;
  final double? distanceKm;
  final bool isSample;
}

class TransitRoute {
  TransitRoute.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      name = json['name'] as String,
      origin = json['origin'] as String,
      destination = json['destination'] as String,
      isSample = json['is_sample'] == true,
      shape = (json['shape'] as List? ?? [])
          .map(GeoPoint.fromCoordinates)
          .toList(),
      stops = (json['stops'] as List? ?? [])
          .map((s) => TransitStop.fromJson(Map<String, dynamic>.from(s)))
          .toList();
  final int id;
  final String name, origin, destination;
  final bool isSample;
  final List<GeoPoint> shape;
  final List<TransitStop> stops;
}

class LivePosition {
  LivePosition.fromJson(Map<String, dynamic> json)
    : point = GeoPoint(
        (json['latitude'] as num).toDouble(),
        (json['longitude'] as num).toDouble(),
      ),
      speedKmh = (json['speed_kmh'] as num?)?.toDouble(),
      capturedAt = DateTime.parse(json['captured_at'] as String).toUtc(),
      serverStale = json['is_stale'] == true;
  final GeoPoint point;
  final double? speedKmh;
  final DateTime capturedAt;
  final bool serverStale;
  Duration get age => DateTime.now().toUtc().difference(capturedAt);
  bool get isStale => serverStale || age > const Duration(seconds: 30);
}

class TransitTrip {
  TransitTrip.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      busId = json['bus_id'] as int,
      routeId = json['route_id'] as int,
      busRegistration = json['bus_registration'] as String,
      routeName = json['route_name'] as String,
      destination = json['destination'] as String,
      status = json['status'] as String,
      isSample = json['is_sample'] == true,
      startedAt = DateTime.tryParse(json['started_at'] as String? ?? ''),
      position = json['position'] == null
          ? null
          : LivePosition.fromJson(Map<String, dynamic>.from(json['position'])),
      nextStop = json['next_stop'] == null
          ? null
          : TransitStop.fromJson(Map<String, dynamic>.from(json['next_stop']));
  final int id, busId, routeId;
  final String busRegistration, routeName, destination, status;
  final bool isSample;
  final DateTime? startedAt;
  final LivePosition? position;
  final TransitStop? nextStop;
  bool get active => status == 'active';
}

class Vehicle {
  Vehicle.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      registration = json['registration_number'] as String,
      capacity = json['capacity'] as int? ?? 45,
      active = json['active'] != false;
  final int id;
  final String registration;
  final int capacity;
  final bool active;
}

class Arrival {
  Arrival.fromJson(Map<String, dynamic> json)
    : tripId = json['trip_id'] as int,
      busRegistration = json['bus_registration'] as String,
      routeName = json['route_name'] as String,
      etaMinutes = (json['eta_minutes'] as num?)?.toDouble(),
      status = json['status'] as String,
      capturedAt = DateTime.tryParse(json['captured_at'] as String? ?? '');
  final int tripId;
  final String busRegistration, routeName, status;
  final double? etaMinutes;
  final DateTime? capturedAt;
  bool get fresh =>
      status == 'tracking' &&
      capturedAt != null &&
      DateTime.now().toUtc().difference(capturedAt!.toUtc()) <=
          const Duration(seconds: 30);
}

class ServiceIncident {
  ServiceIncident.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      tripId = json['trip_id'] as int,
      type = json['type'] as String,
      note = json['note'] as String? ?? '',
      busRegistration = json['bus_registration'] as String,
      routeName = json['route_name'] as String,
      verified = json['admin_verified'] == true,
      workStatus = json['work_status'] as String;
  final int id, tripId;
  final String type, note, busRegistration, routeName, workStatus;
  final bool verified;
}

class PlaceResult {
  PlaceResult.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String,
      point = GeoPoint(
        (json['latitude'] as num).toDouble(),
        (json['longitude'] as num).toDouble(),
      );
  final String name;
  final GeoPoint point;
}

class WalkingRoute {
  WalkingRoute.fromJson(Map<String, dynamic> json)
    : points = (json['coordinates'] as List)
          .map(GeoPoint.fromCoordinates)
          .toList(),
      distanceMetres = (json['distance_m'] as num).toDouble(),
      durationSeconds = (json['duration_s'] as num).toDouble();
  final List<GeoPoint> points;
  final double distanceMetres, durationSeconds;
}

class JourneyOption {
  JourneyOption.fromJson(Map<String, dynamic> json)
    : route = TransitRoute.fromJson(Map<String, dynamic>.from(json['route'])),
      fromStop = TransitStop.fromJson(
        Map<String, dynamic>.from(json['from_stop']),
      ),
      toStop = TransitStop.fromJson(Map<String, dynamic>.from(json['to_stop'])),
      stopCount = json['stop_count'] as int,
      arrivals = (json['arrivals'] as List? ?? [])
          .map((j) => Arrival.fromJson(Map<String, dynamic>.from(j)))
          .toList();
  final TransitRoute route;
  final TransitStop fromStop, toStop;
  final int stopCount;
  final List<Arrival> arrivals;
}

class CrewMember {
  CrewMember.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      name = json['name'] as String,
      phone = json['phone'] as String,
      role = json['role'] as String? ?? 'driver';
  final int id;
  final String name, phone, role;
}

class FleetSnapshot {
  FleetSnapshot.fromJson(Map<String, dynamic> json)
    : vehicles = (json['buses'] as List? ?? [])
          .map((j) => Vehicle.fromJson(Map<String, dynamic>.from(j)))
          .toList(),
      routes = (json['routes'] as List? ?? [])
          .map((j) => TransitRoute.fromJson(Map<String, dynamic>.from(j)))
          .toList(),
      crew = (json['crew'] as List? ?? [])
          .map((j) => CrewMember.fromJson(Map<String, dynamic>.from(j)))
          .toList(),
      trips = (json['active_trips'] as List? ?? [])
          .map((j) => TransitTrip.fromJson(Map<String, dynamic>.from(j)))
          .toList();
  final List<Vehicle> vehicles;
  final List<TransitRoute> routes;
  final List<CrewMember> crew;
  final List<TransitTrip> trips;
}

class DemoConfiguration {
  const DemoConfiguration({
    this.demoMode = false,
    this.appName = 'Sarathy',
    this.placeSearch = false,
    this.walkingDirections = false,
  });
  factory DemoConfiguration.fromJson(Map<String, dynamic> json) {
    final capabilities = json['capabilities'] as Map? ?? {};
    return DemoConfiguration(
      demoMode: json['demo_mode'] == true,
      appName: json['app_name'] as String? ?? 'Sarathy',
      placeSearch: capabilities['place_search'] == true,
      walkingDirections: capabilities['walking_directions'] == true,
    );
  }
  final bool demoMode, placeSearch, walkingDirections;
  final String appName;
}

/// Operator route forms use this input type rather than editing API models.
class RouteStopInput {
  const RouteStopInput({
    required this.name,
    required this.point,
    required this.sequence,
  });
  factory RouteStopInput.fromStop(TransitStop stop) => RouteStopInput(
    name: stop.name,
    point: stop.point,
    sequence: stop.sequence,
  );
  final String name;
  final GeoPoint point;
  final int sequence;
  Map<String, dynamic> toJson() => {
    'name': name,
    'sequence': sequence,
    'latitude': point.latitude,
    'longitude': point.longitude,
  };
}
