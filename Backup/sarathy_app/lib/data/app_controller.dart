import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../core/config.dart';
import 'api_client.dart';
import 'location_service.dart';
import 'models.dart';
import 'preferences.dart';

/// Coordinates screens and services. Session generations make late HTTP,
/// permission and GPS callbacks harmless after logout or an account switch.
class AppController extends ChangeNotifier {
  AppController({
    required this.api,
    required this.preferences,
    LocationService? location,
  }) : location = location ?? LocationService() {
    savedStops = preferences.savedStopsFor(api.baseUrl);
    themeName = preferences.theme;
    _queue = preferences.pendingGps;
    _restorePublicCache();
  }

  final ApiClient api;
  final AppPreferences preferences;
  final LocationService location;
  List<TransitStop> stops = [];
  List<TransitRoute> routes = [];
  List<TransitTrip> trips = [];
  List<ServiceIncident> alerts = [], incidents = [];
  List<Vehicle> vehicles = [], operatorVehicles = [];
  List<TransitRoute> crewRoutes = [], operatorRoutes = [];
  List<CrewMember> operatorCrew = [];
  List<TransitTrip> operatorTrips = [];
  late Set<int> savedStops;
  late String themeName;
  String? role, error, gpsError, operatorError, sessionMessage;
  String crewName = '';
  int? crewId;
  TransitTrip? activeTrip;
  GeoPoint? userLocation, crewLocation;
  DateTime? lastCapture, lastUpload, lastUploadedCapture, lastUpdated;
  bool get hasFreshUploadedGps =>
      sharing &&
      lastUploadedCapture != null &&
      DateTime.now().toUtc().difference(lastUploadedCapture!.toUtc()) <=
          const Duration(seconds: 30);
  bool loading = false, busy = false, sharing = false;
  bool isOffline = false, hasCachedData = false;
  int uploadedCount = 0;
  Map<String, dynamic> stats = {};
  DemoConfiguration demoConfiguration = const DemoConfiguration();
  bool get demoMode => demoConfiguration.demoMode || AppConfig.demoBuild;
  bool get placeSearchAvailable => demoConfiguration.placeSearch;
  bool get walkingDirectionsAvailable => demoConfiguration.walkingDirections;
  bool get serverConfigured => Uri.tryParse(api.baseUrl)?.hasAuthority == true;

  late List<Map<String, dynamic>> _queue;
  StreamSubscription<Position>? _gps;
  Timer? _refreshTimer, _flushTimer, _captureTimer;
  Future<void>? _publicRefresh, _operatorRefresh, _flushOperation;
  Future<void> _queueWriteTail = Future<void>.value();
  DateTime? _lastQueuedAt;
  DateTime? _lastConfigRead;
  int _session = 0, _capture = 0, _flushGeneration = 0, _tripOperation = 0;
  int? _samplingCapture;
  bool _disposed = false, _tripBusy = false, _shareStarting = false;
  bool get tripBusy => _tripBusy;
  int get pendingCount => _queue
      .where((p) => p['crew_id'] == crewId && p['server'] == api.baseUrl)
      .length;
  ThemeMode get themeMode => switch (themeName) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  bool _current(int session) => !_disposed && session == _session;
  bool _currentCrew(int session, int id) =>
      _current(session) && role == 'crew' && crewId == id && api.token != null;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Future<void> initialize() async {
    await refreshHome();
    if (_disposed) return;
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      unawaited(refreshHome(silent: true));
      if (role == 'operator') unawaited(refreshOperator(silent: true));
    });
    _flushTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(flushQueue()),
    );
  }

  void _restorePublicCache() {
    final cache = preferences.publicCacheFor(api.baseUrl);
    if (cache == null) return;
    try {
      stops = (cache.data['stops'] as List)
          .map((j) => TransitStop.fromJson(Map<String, dynamic>.from(j)))
          .toList();
      routes = (cache.data['routes'] as List)
          .map((j) => TransitRoute.fromJson(Map<String, dynamic>.from(j)))
          .toList();
      alerts = (cache.data['alerts'] as List? ?? [])
          .map((j) => ServiceIncident.fromJson(Map<String, dynamic>.from(j)))
          .toList();
      if (cache.data['config'] is Map) {
        demoConfiguration = DemoConfiguration.fromJson(
          Map<String, dynamic>.from(cache.data['config']),
        );
      }
      lastUpdated = cache.fetchedAt;
      hasCachedData = true;
      isOffline = true;
      // Never restore live trips or arrivals from disk as if they were current.
    } catch (_) {
      stops = [];
      routes = [];
      alerts = [];
    }
  }

  Future<void> refreshHome({bool silent = false}) {
    if (_disposed) return Future<void>.value();
    return _publicRefresh ??= _readPublicData(
      silent,
    ).whenComplete(() => _publicRefresh = null);
  }

  Future<void> _readPublicData(bool silent) async {
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      final query = userLocation == null
          ? null
          : {
              'lat': '${userLocation!.latitude}',
              'lng': '${userLocation!.longitude}',
            };
      final values = await Future.wait([
        api.get('public/stops', query),
        api.get('public/routes'),
        api.get('public/trips'),
        api.get('public/alerts'),
      ]);
      if (_disposed) return;
      stops = (values[0] as List).map((j) => TransitStop.fromJson(j)).toList();
      routes = (values[1] as List)
          .map((j) => TransitRoute.fromJson(j))
          .toList();
      trips = (values[2] as List).map((j) => TransitTrip.fromJson(j)).toList();
      alerts = (values[3] as List)
          .map((j) => ServiceIncident.fromJson(j))
          .toList();
      lastUpdated = DateTime.now().toUtc();
      hasCachedData = true;
      isOffline = false;
      error = null;
      notifyListeners();
      // Optional configuration must not prevent the core passenger data loading.
      Map<String, dynamic>? config;
      if (_lastConfigRead == null ||
          DateTime.now().difference(_lastConfigRead!) >=
              const Duration(minutes: 1)) {
        _lastConfigRead = DateTime.now();
        try {
          final value = await api.get('public/config');
          if (value is Map) {
            config = Map<String, dynamic>.from(value);
            if (!_disposed) {
              demoConfiguration = DemoConfiguration.fromJson(config);
            }
          }
        } on ApiException {
          /* Older or waking servers can still serve routes. */
        }
      }
      if (_disposed) return;
      try {
        await preferences.savePublicCache(api.baseUrl, {
          'stops': values[0],
          'routes': values[1],
          'alerts': values[3],
          'config':
              config ??
              {
                'demo_mode': demoMode,
                'app_name': demoConfiguration.appName,
                'capabilities': {
                  'place_search': placeSearchAvailable,
                  'walking_directions': walkingDirectionsAvailable,
                },
              },
        }, lastUpdated!);
      } catch (_) {
        /* Online browsing still works if local cache storage fails. */
      }
    } catch (e) {
      if (!_disposed) {
        isOffline = true;
        error = e.toString();
      }
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> locate() async {
    final position = await location.current();
    if (_disposed) return;
    userLocation = GeoPoint(position.latitude, position.longitude);
    await refreshHome();
  }

  Future<void> toggleSaved(int id) async {
    if (!savedStops.add(id)) savedStops.remove(id);
    await preferences.saveStopsFor(api.baseUrl, savedStops);
    notifyListeners();
  }

  Future<void> setTheme(String mode) async {
    themeName = mode;
    await preferences.saveTheme(mode);
    notifyListeners();
  }

  Future<List<Arrival>> arrivals(int stopId) async =>
      (await api.get('eta/$stopId') as List)
          .map((j) => Arrival.fromJson(j))
          .toList();
  Future<TransitTrip> trip(int id) async =>
      TransitTrip.fromJson(await api.get('public/trips/$id'));
  Future<TransitRoute> route(int id) async =>
      TransitRoute.fromJson(await api.get('public/routes/$id'));
  Future<List<JourneyOption>> findJourneys(
    int fromStopId,
    int toStopId,
  ) async =>
      (await api.get('public/journeys', {
                'from_stop_id': '$fromStopId',
                'to_stop_id': '$toStopId',
              })
              as List)
          .map((j) => JourneyOption.fromJson(Map<String, dynamic>.from(j)))
          .toList();
  Future<List<PlaceResult>> places(String query) async =>
      (await api.get('geo/search', {'q': query}) as List)
          .map((j) => PlaceResult.fromJson(j))
          .toList();
  Future<WalkingRoute> walkTo(GeoPoint target) async {
    if (userLocation == null) await locate();
    return WalkingRoute.fromJson(
      await api.get('geo/walk', {
        'from_lat': '${userLocation!.latitude}',
        'from_lng': '${userLocation!.longitude}',
        'to_lat': '${target.latitude}',
        'to_lng': '${target.longitude}',
      }),
    );
  }

  Future<void> login(
    String requestedRole,
    String identifier,
    String password,
  ) async {
    if (requestedRole != 'crew' && requestedRole != 'operator') {
      throw const ApiException('Choose a staff role.');
    }
    await logout();
    final session = ++_session;
    busy = true;
    sessionMessage = null;
    notifyListeners();
    try {
      final json = await api.post(
        'auth/$requestedRole/login',
        requestedRole == 'crew'
            ? {'phone': identifier.trim(), 'password': password}
            : {'username': identifier.trim(), 'password': password},
        form: requestedRole == 'operator',
      );
      if (!_current(session)) return;
      api.token = json['access_token'] as String;
      role = requestedRole;
      if (role == 'crew') {
        await refreshCrew();
      } else {
        await refreshOperator();
      }
    } catch (_) {
      if (_current(session)) {
        api.token = null;
        role = null;
      }
      rethrow;
    } finally {
      if (_current(session)) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshCrew() async {
    _requireRole('crew', requireCrewId: false);
    final session = _session;
    try {
      final json = await api.get('crew/assignments');
      if (!_current(session) || role != 'crew') return;
      final nextTrip = json['active_trip'] == null
          ? null
          : TransitTrip.fromJson(json['active_trip']);
      if (activeTrip?.id != nextTrip?.id) {
        await stopSharing();
        if (!_current(session)) return;
        crewLocation = null;
        lastCapture = null;
        lastUpload = null;
        lastUploadedCapture = null;
        _lastQueuedAt = null;
      }
      crewId = json['crew_id'] as int;
      crewName = json['crew_name'] as String;
      vehicles = (json['buses'] as List)
          .map((j) => Vehicle.fromJson(j))
          .toList();
      crewRoutes = (json['routes'] as List)
          .map((j) => TransitRoute.fromJson(j))
          .toList();
      activeTrip = nextTrip;
      _queue.removeWhere(
        (p) =>
            p['crew_id'] == crewId &&
            p['server'] == api.baseUrl &&
            p['trip_id'] != nextTrip?.id,
      );
      await _persistQueue();
      notifyListeners();
    } on ApiException catch (e) {
      await _staffFailure(e, session);
      rethrow;
    }
  }

  Future<void> startTrip(int busId, int routeId) async {
    _requireRole('crew');
    if (_tripBusy) {
      throw const ApiException('A trip update is already in progress.');
    }
    final session = _session, currentCrew = crewId!;
    final operation = ++_tripOperation;
    _tripBusy = true;
    notifyListeners();
    try {
      await location.ensurePermission();
      if (!_currentCrew(session, currentCrew)) return;
      final json = await api.post('trips/start', {
        'bus_id': busId,
        'route_id': routeId,
      });
      if (!_currentCrew(session, currentCrew)) return;
      activeTrip = TransitTrip.fromJson(json);
      uploadedCount = 0;
      lastUpload = null;
      lastUploadedCapture = null;
      crewLocation = null;
      lastCapture = null;
      _lastQueuedAt = null;
      notifyListeners();
      await startSharing();
      unawaited(refreshHome(silent: true));
    } on ApiException catch (e) {
      await _staffFailure(e, session);
      rethrow;
    } finally {
      if (operation == _tripOperation) {
        _tripBusy = false;
        notifyListeners();
      }
    }
  }

  Future<void> startSharing() async {
    _requireRole('crew');
    if (activeTrip == null || sharing || _shareStarting) return;
    final session = _session, currentCrew = crewId!, tripId = activeTrip!.id;
    final capture = ++_capture;
    _shareStarting = true;
    try {
      await location.ensurePermission();
      if (!_validCapture(
        session,
        currentCrew,
        tripId,
        capture,
        requireSharing: false,
      )) {
        return;
      }
      sharing = true;
      gpsError = null;
      _gps = location.stream().listen(
        (position) =>
            unawaited(_record(position, session, currentCrew, tripId, capture)),
        onError: (Object e) {
          if (_validCapture(session, currentCrew, tripId, capture)) {
            gpsError =
                'Waiting for a fresh location. Check location access if this continues.';
            notifyListeners();
          }
        },
      );
      _captureTimer?.cancel();
      _captureTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) =>
            unawaited(_sampleLocation(session, currentCrew, tripId, capture)),
      );
      notifyListeners();
      await _sampleLocation(session, currentCrew, tripId, capture);
      unawaited(flushQueue());
    } finally {
      if (capture == _capture) _shareStarting = false;
    }
  }

  bool _validCapture(
    int session,
    int currentCrew,
    int tripId,
    int capture, {
    bool requireSharing = true,
  }) =>
      _currentCrew(session, currentCrew) &&
      activeTrip?.id == tripId &&
      capture == _capture &&
      (!requireSharing || sharing);

  Future<void> _sampleLocation(
    int session,
    int currentCrew,
    int tripId,
    int capture,
  ) async {
    if (_samplingCapture == capture ||
        !_validCapture(session, currentCrew, tripId, capture)) {
      return;
    }
    _samplingCapture = capture;
    try {
      await _record(
        await location.current(),
        session,
        currentCrew,
        tripId,
        capture,
      );
    } catch (e) {
      if (_validCapture(session, currentCrew, tripId, capture)) {
        gpsError = e.toString();
        notifyListeners();
      }
    } finally {
      if (_samplingCapture == capture) _samplingCapture = null;
    }
  }

  Future<void> _record(
    Position position,
    int session,
    int currentCrew,
    int tripId,
    int capture,
  ) async {
    if (!_validCapture(session, currentCrew, tripId, capture)) return;
    final captured = position.timestamp.toUtc();
    if (!position.latitude.isFinite ||
        !position.longitude.isFinite ||
        position.latitude.abs() > 90 ||
        position.longitude.abs() > 180) {
      return;
    }
    if (activeTrip!.startedAt != null &&
        captured.isBefore(activeTrip!.startedAt!.toUtc())) {
      return;
    }
    if (_lastQueuedAt != null && !captured.isAfter(_lastQueuedAt!)) return;
    _lastQueuedAt = captured;
    crewLocation = GeoPoint(position.latitude, position.longitude);
    lastCapture = captured;
    final speed = position.speed.isFinite && position.speed >= 0
        ? min(200.0, position.speed * 3.6)
        : null;
    _queue.add({
      'server': api.baseUrl,
      'crew_id': currentCrew,
      'trip_id': tripId,
      'latitude': position.latitude,
      'longitude': position.longitude,
      'speed_kmh': speed,
      'captured_at': captured.toIso8601String(),
      'event_id':
          '${captured.microsecondsSinceEpoch}-${Random().nextInt(0x7fffffff)}',
    });
    if (_queue.length > 2000) _queue.removeRange(0, _queue.length - 2000);
    try {
      await _persistQueue();
    } catch (_) {
      if (_currentCrew(session, currentCrew)) {
        gpsError =
            'Location is waiting in memory; local storage is unavailable.';
      }
    }
    notifyListeners();
    unawaited(flushQueue());
  }

  /// Queue writes serialize too: an older slow save can never overwrite a
  /// newer acknowledgement or a trip-completion clear on local storage.
  Future<void> _persistQueue() {
    final operation = _queueWriteTail
        .catchError((Object _) {})
        .then(
          (_) => preferences.saveGps(
            _queue.map((p) => Map<String, dynamic>.from(p)).toList(),
          ),
        );
    _queueWriteTail = operation;
    return operation;
  }

  Future<void> flushQueue() {
    if (_flushOperation != null) return _flushOperation!;
    if (_disposed ||
        role != 'crew' ||
        crewId == null ||
        activeTrip == null ||
        api.token == null) {
      return Future<void>.value();
    }
    final session = _session, currentCrew = crewId!, tripId = activeTrip!.id;
    final generation = _flushGeneration;
    return _flushOperation = _sendPending(
      session,
      currentCrew,
      tripId,
      generation,
    ).whenComplete(() => _flushOperation = null);
  }

  Future<void> _sendPending(
    int session,
    int currentCrew,
    int tripId,
    int generation,
  ) async {
    try {
      while (_currentCrew(session, currentCrew) &&
          activeTrip?.id == tripId &&
          generation == _flushGeneration) {
        final candidates =
            _queue
                .where(
                  (p) =>
                      p['crew_id'] == currentCrew &&
                      p['server'] == api.baseUrl &&
                      p['trip_id'] == tripId,
                )
                .toList()
              ..sort(
                (a, b) => (a['captured_at'] as String).compareTo(
                  b['captured_at'] as String,
                ),
              );
        if (candidates.isEmpty) break;
        final point = candidates.first;
        try {
          await api.post(
            'trips/ping',
            Map<String, dynamic>.from(point)
              ..remove('crew_id')
              ..remove('server'),
          );
          _queue.removeWhere(
            (p) =>
                p['server'] == api.baseUrl &&
                p['crew_id'] == currentCrew &&
                p['event_id'] == point['event_id'],
          );
          if (_currentCrew(session, currentCrew)) {
            uploadedCount++;
            lastUpload = DateTime.now();
            final acknowledged = DateTime.parse(point['captured_at'] as String);
            if (lastUploadedCapture == null ||
                acknowledged.isAfter(lastUploadedCapture!)) {
              lastUploadedCapture = acknowledged;
            }
            gpsError = null;
          }
        } on ApiException catch (e) {
          if (_currentCrew(session, currentCrew)) gpsError = e.message;
          if (e.statusCode == 422) {
            _queue.remove(point);
          } else {
            if (e.unauthorized) await _staffFailure(e, session);
            break;
          }
        }
        try {
          await _persistQueue();
        } catch (_) {
          if (_currentCrew(session, currentCrew)) {
            gpsError = 'Upload acknowledged; retrying the local queue update.';
          }
          break;
        }
      }
    } finally {
      notifyListeners();
    }
  }

  Future<void> endTrip() async {
    _requireRole('crew');
    final current = activeTrip;
    if (current == null) return;
    if (_tripBusy) {
      throw const ApiException('A trip update is already in progress.');
    }
    final session = _session,
        currentCrew = crewId!,
        operation = ++_tripOperation;
    _tripBusy = true;
    notifyListeners();
    try {
      await stopSharing();
      _flushGeneration++; // Finish an in-flight packet, rather than draining a long backlog.
      await _flushOperation;
      if (!_currentCrew(session, currentCrew)) return;
      await api.post('trips/end/${current.id}', {});
      if (!_currentCrew(session, currentCrew)) return;
      _queue.removeWhere(
        (p) =>
            p['trip_id'] == current.id &&
            p['crew_id'] == currentCrew &&
            p['server'] == api.baseUrl,
      );
      await _persistQueue();
      activeTrip = null;
      gpsError = null;
      crewLocation = null;
      lastCapture = null;
      lastUpload = null;
      lastUploadedCapture = null;
      await refreshHome(silent: true);
      notifyListeners();
    } on ApiException catch (e) {
      await _staffFailure(e, session);
      rethrow;
    } finally {
      if (operation == _tripOperation) {
        _tripBusy = false;
        notifyListeners();
      }
    }
  }

  Future<void> stopSharing() async {
    sharing = false;
    _capture++;
    _shareStarting = false;
    _captureTimer?.cancel();
    _captureTimer = null;
    final previous = _gps;
    _gps = null;
    await previous?.cancel();
    notifyListeners();
  }

  Future<void> reportIncident(String type, String note) async {
    _requireRole('crew');
    if (activeTrip == null) {
      throw const ApiException('Start a trip before reporting an incident.');
    }
    final session = _session;
    try {
      await api.post('trips/incident', {
        'trip_id': activeTrip!.id,
        'type': type,
        'note': note.trim(),
      });
    } on ApiException catch (e) {
      await _staffFailure(e, session);
      rethrow;
    }
  }

  Future<void> refreshOperator({bool silent = false}) {
    if (_operatorRefresh != null) return _operatorRefresh!;
    late final Future<void> operation;
    operation = _readOperator(silent).whenComplete(() {
      if (identical(_operatorRefresh, operation)) _operatorRefresh = null;
    });
    _operatorRefresh = operation;
    return operation;
  }

  Future<void> _readOperator(bool silent) async {
    _requireRole('operator');
    final session = _session;
    try {
      final values = await Future.wait([
        api.get('admin/incidents'),
        api.get('admin/stats'),
        api.get('admin/fleet'),
      ]);
      if (!_current(session) || role != 'operator') return;
      incidents = (values[0] as List)
          .map((j) => ServiceIncident.fromJson(j))
          .toList();
      stats = Map<String, dynamic>.from(values[1]);
      _applyFleet(FleetSnapshot.fromJson(Map<String, dynamic>.from(values[2])));
      operatorError = null;
    } on ApiException catch (e) {
      if (_current(session)) operatorError = e.message;
      await _staffFailure(e, session);
      if (!silent) rethrow;
    } catch (e) {
      if (_current(session)) operatorError = e.toString();
      if (!silent) rethrow;
    }
    notifyListeners();
  }

  Future<void> refreshFleet() async {
    _requireRole('operator');
    final session = _session;
    try {
      final json = await api.get('admin/fleet');
      if (_current(session) && role == 'operator') {
        _applyFleet(FleetSnapshot.fromJson(json));
        operatorError = null;
        notifyListeners();
      }
    } on ApiException catch (e) {
      await _staffFailure(e, session);
      rethrow;
    }
  }

  void _applyFleet(FleetSnapshot fleet) {
    operatorVehicles = fleet.vehicles;
    operatorRoutes = fleet.routes;
    operatorCrew = fleet.crew;
    operatorTrips = fleet.trips;
  }

  Future<void> _operatorMutation(Future<dynamic> Function() mutation) async {
    _requireRole('operator');
    final session = _session;
    try {
      await mutation();
      if (_current(session) && role == 'operator') await refreshOperator();
    } on ApiException catch (e) {
      await _staffFailure(e, session);
      rethrow;
    }
  }

  Future<void> createBus(String registration, int capacity) =>
      _operatorMutation(
        () => api.post('buses', {
          'registration_number': registration.trim(),
          'capacity': capacity,
        }),
      );
  Future<void> updateBus(
    int id, {
    String? registration,
    int? capacity,
    bool? active,
  }) => _operatorMutation(
    () => api.patch('buses/$id', {
      if (registration != null) 'registration_number': registration.trim(),
      'capacity': ?capacity,
      'active': ?active,
    }),
  );
  Future<void> saveRoute({
    int? id,
    required String name,
    required String origin,
    required String destination,
    required List<RouteStopInput> stops,
    List<GeoPoint> shape = const [],
  }) => _operatorMutation(() {
    final body = {
      'name': name.trim(),
      'origin': origin.trim(),
      'destination': destination.trim(),
      'stops': stops.map((s) => s.toJson()).toList(),
      'shape': shape.map((p) => p.coordinates).toList(),
    };
    return id == null ? api.post('routes', body) : api.put('routes/$id', body);
  });
  Future<void> createCrew(
    String name,
    String phone,
    String password, {
    String role = 'driver',
  }) => _operatorMutation(
    () => api.post('crew', {
      'name': name.trim(),
      'phone': phone.trim(),
      'password': password,
      'role': role,
    }),
  );
  Future<void> updateCrew(
    int id, {
    String? name,
    String? phone,
    String? role,
    String? password,
  }) => _operatorMutation(
    () => api.patch('crew/$id', {
      if (name != null) 'name': name.trim(),
      if (phone != null) 'phone': phone.trim(),
      'role': ?role,
      if (password != null && password.isNotEmpty) 'password': password,
    }),
  );
  Future<void> verifyIncident(int id) =>
      _operatorMutation(() => api.post('admin/incidents/$id/verify', {}));
  Future<void> updateIncident(int id, String status) => _operatorMutation(
    () => api.patch('admin/incidents/$id', {'work_status': status}),
  );

  void _requireRole(String expected, {bool requireCrewId = true}) {
    if (_disposed ||
        role != expected ||
        api.token == null ||
        (expected == 'crew' && requireCrewId && crewId == null)) {
      throw const ApiException('Sign in again to open this workspace.', 401);
    }
  }

  Future<void> _staffFailure(ApiException error, int session) async {
    if (error.unauthorized && _current(session) && role != null) {
      await logout();
      sessionMessage =
          'Your session expired. Sign in again to resume your work.';
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _session++;
    _operatorRefresh = null;
    _tripOperation++;
    _flushGeneration++;
    _tripBusy = false;
    busy = false;
    api.token = null;
    role = null;
    crewId = null;
    activeTrip = null;
    crewName = '';
    crewLocation = null;
    lastCapture = null;
    lastUpload = null;
    lastUploadedCapture = null;
    _lastQueuedAt = null;
    uploadedCount = 0;
    gpsError = null;
    vehicles = [];
    crewRoutes = [];
    incidents = [];
    stats = {};
    operatorVehicles = [];
    operatorRoutes = [];
    operatorCrew = [];
    operatorTrips = [];
    operatorError = null;
    await stopSharing();
    // Acknowledged in-flight packets may still remove themselves safely, while
    // every unsent packet stays persisted for that crew's next authenticated login.
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    _capture++;
    _flushGeneration++;
    _refreshTimer?.cancel();
    _flushTimer?.cancel();
    _captureTimer?.cancel();
    unawaited(_gps?.cancel());
    api.close();
    super.dispose();
  }
}
