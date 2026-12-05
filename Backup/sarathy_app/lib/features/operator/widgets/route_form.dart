import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/common.dart';
import 'form_page.dart';

class RouteFormScreen extends StatefulWidget {
  const RouteFormScreen({super.key, this.route});
  final TransitRoute? route;
  @override
  State<RouteFormScreen> createState() => _RouteFormScreenState();
}

class _RouteFormScreenState extends State<RouteFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _origin, _destination;
  final List<_StopFields> _stops = [];
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.route?.name);
    _origin = TextEditingController(text: widget.route?.origin);
    _destination = TextEditingController(text: widget.route?.destination);
    final existing = [...?widget.route?.stops]
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    _stops.addAll(existing.map(_StopFields.fromStop));
    while (_stops.length < 2) {
      _stops.add(_StopFields());
    }
  }

  void _move(int from, int to) {
    setState(() {
      final stop = _stops.removeAt(from);
      _stops.insert(to, stop);
    });
  }

  String? _coordinate(String? value, double min, double max) {
    final number = double.tryParse(value?.trim() ?? '');
    return number == null || !number.isFinite || number < min || number > max
        ? 'Enter a value from $min to $max'
        : null;
  }

  /// Preserve imported road geometry for text-only edits. A changed stop pattern
  /// returns to the honest stop-to-stop line until road geometry is supplied.
  List<GeoPoint> _shapeFor(List<RouteStopInput> stops) {
    final previous = [...?widget.route?.stops]
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    if (previous.length != stops.length) return [];
    for (var index = 0; index < stops.length; index++) {
      if (previous[index].point.latitude != stops[index].point.latitude ||
          previous[index].point.longitude != stops[index].point.longitude) {
        return [];
      }
    }
    return widget.route?.shape ?? [];
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final running =
        widget.route != null &&
        app.operatorTrips.any((trip) => trip.routeId == widget.route!.id);
    return FleetFormPage(
      title: widget.route == null ? 'Add route' : 'Edit route',
      saveLabel: widget.route == null ? 'Create route' : 'Save route',
      formKey: _form,
      onSave: () async {
        // This can change while the form is open; the backend checks it too.
        if (running) {
          throw StateError('Complete running trips before editing this route.');
        }
        final stops = [
          for (var index = 0; index < _stops.length; index++)
            RouteStopInput(
              name: _stops[index].name.text.trim(),
              point: GeoPoint(
                double.parse(_stops[index].latitude.text.trim()),
                double.parse(_stops[index].longitude.text.trim()),
              ),
              sequence: index,
            ),
        ];
        await app.saveRoute(
          id: widget.route?.id,
          name: _name.text.trim(),
          origin: _origin.text.trim(),
          destination: _destination.text.trim(),
          stops: stops,
          shape: _shapeFor(stops),
        );
      },
      children: [
        if (running)
          const ErrorNotice(
            'This route has a running trip. Complete it before saving changes.',
          ),
        const Text(
          'Create a separate route for each direction. List stops in the order the bus reaches them.',
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _name,
          maxLength: 255,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Route name',
            hintText: 'Aluva → Edappally',
            prefixIcon: Icon(Icons.route_outlined),
          ),
          validator: requiredText,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _origin,
          maxLength: 255,
          decoration: const InputDecoration(labelText: 'Origin'),
          validator: requiredText,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _destination,
          maxLength: 255,
          decoration: const InputDecoration(labelText: 'Destination'),
          validator: requiredText,
        ),
        const SectionTitle(
          'Stops in travel order',
          subtitle:
              'Use verified latitude and longitude for each stop. New or moved stops draw a line between stops; this is not turn-by-turn road navigation.',
        ),
        for (var index = 0; index < _stops.length; index++) _stopEditor(index),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _stops.length >= 500
              ? null
              : () => setState(() => _stops.add(_StopFields())),
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Add another stop'),
        ),
      ],
    );
  }

  Widget _stopEditor(int index) {
    final stop = _stops[index];
    return Card(
      key: ObjectKey(stop),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Stop ${index + 1}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                IconButton(
                  tooltip: 'Move stop ${index + 1} up',
                  onPressed: index == 0 ? null : () => _move(index, index - 1),
                  icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Move stop ${index + 1} down',
                  onPressed: index == _stops.length - 1
                      ? null
                      : () => _move(index, index + 1),
                  icon: const Icon(Icons.arrow_downward_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Remove stop ${index + 1}',
                  onPressed: _stops.length <= 2
                      ? null
                      : () {
                          setState(() => _stops.removeAt(index));
                          stop.dispose();
                        },
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: stop.name,
              maxLength: 255,
              decoration: const InputDecoration(labelText: 'Stop name'),
              validator: requiredText,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: stop.latitude,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Latitude',
                hintText: '10.1096',
              ),
              validator: (value) => _coordinate(value, -90, 90),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: stop.longitude,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Longitude',
                hintText: '76.3495',
              ),
              validator: (value) => _coordinate(value, -180, 180),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _origin.dispose();
    _destination.dispose();
    for (final stop in _stops) {
      stop.dispose();
    }
    super.dispose();
  }
}

class _StopFields {
  _StopFields({String? name, double? latitude, double? longitude})
    : name = TextEditingController(text: name),
      latitude = TextEditingController(text: latitude?.toString()),
      longitude = TextEditingController(text: longitude?.toString());
  factory _StopFields.fromStop(TransitStop stop) => _StopFields(
    name: stop.name,
    latitude: stop.point.latitude,
    longitude: stop.point.longitude,
  );
  final TextEditingController name, latitude, longitude;
  void dispose() {
    name.dispose();
    latitude.dispose();
    longitude.dispose();
  }
}
