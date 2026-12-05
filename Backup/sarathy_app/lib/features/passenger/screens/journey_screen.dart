import 'dart:async';
import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../widgets/network_notice.dart';
import '../widgets/stop_picker.dart';
import 'route_screen.dart';
import 'tracking_screen.dart';

class JourneyScreen extends StatefulWidget {
  const JourneyScreen({super.key, this.isActive = true});
  final bool isActive;
  @override
  State<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends State<JourneyScreen> {
  TransitStop? _from, _to;
  List<JourneyOption>? _results;
  bool _searching = false;
  bool _hasSearched = false;
  String? _error;
  int _generation = 0;
  Timer? _timer;
  Future<void>? _request;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !widget.isActive || !_hasSearched || _request != null) {
        return;
      }
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
      if (ModalRoute.of(context)?.isCurrent == false) return;
      if (!AppScope.of(context).isOffline) {
        unawaited(_load(silent: true));
      }
    });
  }

  void _change({TransitStop? from, TransitStop? to}) => setState(() {
    _from = from ?? _from;
    _to = to ?? _to;
    _results = null;
    _error = null;
    _hasSearched = false;
    _generation++;
  });

  Future<void> _search() {
    if (_from == null || _to == null) return Future<void>.value();
    if (_from!.id == _to!.id) {
      setState(() => _error = 'Choose two different stops for your journey.');
      return Future<void>.value();
    }
    _hasSearched = true;
    return _load();
  }

  Future<void> _refresh() async {
    await AppScope.of(context).refreshHome();
    if (mounted && _hasSearched) await _load();
  }

  Future<void> _load({bool silent = false}) {
    if (_request != null) return _request!;
    if (_from == null || _to == null) return Future<void>.value();
    final fromId = _from!.id, toId = _to!.id;
    final generation = ++_generation;
    if (!silent) setState(() => _searching = true);
    late final Future<void> operation;
    operation = _read(fromId, toId, generation).whenComplete(() {
      if (identical(_request, operation)) _request = null;
      if (mounted) setState(() => _searching = false);
    });
    _request = operation;
    return operation;
  }

  Future<void> _read(int fromId, int toId, int generation) async {
    try {
      final results = await AppScope.of(context).findJourneys(fromId, toId);
      if (mounted && generation == _generation) {
        setState(() {
          _results = results;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _error = e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
        children: [
          Text(
            'A good journey\nstarts here.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          Text(
            'Find direct buses between two stops.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          const NetworkNotice(),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Column(
                children: [
                  StopPicker(
                    label: 'From',
                    stops: app.stops,
                    value: _from,
                    onChanged: (stop) => _change(from: stop),
                  ),
                  Row(
                    children: [
                      const SizedBox(width: 48),
                      const Expanded(child: Divider()),
                      IconButton(
                        tooltip: 'Swap stops',
                        onPressed: () => setState(() {
                          final old = _from;
                          _from = _to;
                          _to = old;
                          _results = null;
                          _error = null;
                          _hasSearched = false;
                          _generation++;
                        }),
                        icon: const Icon(
                          Icons.swap_vert_rounded,
                          color: SarathyColors.teal,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                  StopPicker(
                    label: 'To',
                    stops: app.stops,
                    value: _to,
                    icon: Icons.location_on_outlined,
                    onChanged: (stop) => _change(to: stop),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed:
                _from == null || _to == null || _searching || app.isOffline
                ? null
                : _search,
            icon: _searching
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.arrow_forward_rounded),
            label: Text(_searching ? 'Finding your bus…' : 'Find buses'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: ErrorNotice(_error!, onRetry: _search),
            ),
          if (app.stops.isEmpty && !app.loading)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: EmptyState(
                'Stops will be available here once the network loads.',
                title: 'Your network is on its way',
                icon: Icons.alt_route_rounded,
              ),
            ),
          if (_results == null && _error == null)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: EmptyState(
                'Choose where you’re starting and where you want to go. We’ll show services in the right direction.',
                title: 'Two stops. One clear plan.',
                icon: Icons.alt_route_rounded,
              ),
            ),
          if (_results != null) ...[
            SectionTitle(
              '${_results!.length} direct ${_results!.length == 1 ? 'route' : 'routes'}',
              subtitle:
                  'Live arrivals appear when a crew is sharing a recent position.',
            ),
            if (_results!.isEmpty)
              const EmptyState(
                'There is no direct route between these stops in this direction. Try swapping the stops or choose another nearby stop.',
                title: 'No direct service found',
                icon: Icons.route_outlined,
              ),
            ..._results!.map(
              (journey) => _JourneyCard(
                journey: journey,
                offline: app.isOffline || _error != null,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _generation++;
    super.dispose();
  }
}

class _JourneyCard extends StatelessWidget {
  const _JourneyCard({required this.journey, required this.offline});
  final JourneyOption journey;
  final bool offline;
  @override
  Widget build(BuildContext context) {
    final upcoming =
        offline
              ? <Arrival>[]
              : journey.arrivals
                    .where((a) => a.fresh && a.etaMinutes != null)
                    .toList()
          ..sort((a, b) => a.etaMinutes!.compareTo(b.etaMinutes!));
    final next = upcoming.firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 7,
                children: [
                  StatusPill(
                    '${journey.stopCount} stops',
                    icon: Icons.linear_scale_rounded,
                    small: true,
                  ),
                  const StatusPill(
                    'DIRECT',
                    color: SarathyColors.teal,
                    small: true,
                  ),
                  if (journey.route.isSample)
                    const StatusPill(
                      'DEMO',
                      color: Color(0xffaa622c),
                      small: true,
                    ),
                ],
              ),
              const SizedBox(height: 17),
              Text(
                journey.route.name.replaceFirst('Sample · ', ''),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 17),
              _endpoint(
                context,
                Icons.radio_button_checked_rounded,
                journey.fromStop.name,
              ),
              const Padding(
                padding: EdgeInsets.only(left: 8, top: 3, bottom: 3),
                child: SizedBox(height: 15, child: VerticalDivider(width: 1)),
              ),
              _endpoint(
                context,
                Icons.location_on_outlined,
                journey.toStop.name,
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: .35),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 14,
                  runSpacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          offline
                              ? 'Arrivals unavailable'
                              : next == null
                              ? 'No live arrival yet'
                              : 'About ${next.etaMinutes!.ceil()} min',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          offline
                              ? 'Pull down to try again.'
                              : next?.busRegistration ??
                                    'Route available · check again later',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                    if (next != null)
                      IconButton.filled(
                        tooltip: 'Track this bus',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => TrackingScreen(tripId: next.tripId),
                          ),
                        ),
                        icon: const Icon(Icons.arrow_forward_rounded),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RouteScreen(route: journey.route),
                  ),
                ),
                icon: const Icon(Icons.route_rounded, size: 18),
                label: const Text('See route & stops'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _endpoint(BuildContext context, IconData icon, String text) => Row(
    children: [
      Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 12),
      Expanded(
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    ],
  );
}
