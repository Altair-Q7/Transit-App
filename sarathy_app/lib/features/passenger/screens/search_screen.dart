import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/common.dart';
import '../widgets/network_notice.dart';
import '../widgets/transit_tiles.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';
  int _generation = 0;
  List<PlaceResult> _places = [];
  String? _error;
  bool _loading = false;
  Future<void> _findPlaces() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await AppScope.of(context).places(_query.trim());
      if (mounted && generation == _generation) {
        setState(() => _places = results);
      }
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final query = _query.trim().toLowerCase();
    final stops = app.stops
        .where((s) => '${s.name} ${s.routeName}'.toLowerCase().contains(query))
        .toList();
    final routes = app.routes
        .where(
          (r) => '${r.name} ${r.origin} ${r.destination}'
              .toLowerCase()
              .contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Find your way')),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: 'Search stops, routes or destinations',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          setState(() {
                            _query = '';
                            _places = [];
                            _generation++;
                          });
                        },
                      ),
              ),
              onChanged: (value) => setState(() {
                _query = value;
                _generation++;
                _places = [];
                _error = null;
                _loading = false;
              }),
            ),
            const SizedBox(height: 16),
            const NetworkNotice(),
            SectionTitle(query.isEmpty ? 'Browse stops' : 'Matching stops'),
            if (stops.isEmpty)
              const EmptyState(
                'Try another stop name or destination.',
                title: 'No matching stops',
                icon: Icons.search_off_rounded,
              ),
            ...stops.map(StopTile.new),
            const SectionTitle('Routes'),
            if (routes.isEmpty)
              const EmptyState('No routes match this search.'),
            ...routes.map(RouteTile.new),
            if (app.placeSearchAvailable) ...[
              const SectionTitle(
                'Addresses & landmarks',
                subtitle: 'Search the wider city, then find nearby stops.',
              ),
              FilledButton.icon(
                onPressed: query.length < 3 || _loading ? null : _findPlaces,
                icon: const Icon(Icons.travel_explore_rounded),
                label: Text(_loading ? 'Searching…' : 'Search places'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ErrorNotice(_error!),
                ),
              ..._places.map(
                (place) => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: const Icon(Icons.place_outlined),
                      title: Text(place.name),
                      trailing: const Icon(Icons.near_me_outlined),
                      onTap: () async {
                        app.userLocation = place.point;
                        await app.refreshHome();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
