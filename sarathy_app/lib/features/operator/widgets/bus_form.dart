import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import 'form_page.dart';

class BusFormScreen extends StatefulWidget {
  const BusFormScreen({super.key, this.bus});
  final Vehicle? bus;
  @override
  State<BusFormScreen> createState() => _BusFormScreenState();
}

class _BusFormScreenState extends State<BusFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _registration, _capacity;
  late bool _active;
  @override
  void initState() {
    super.initState();
    _registration = TextEditingController(text: widget.bus?.registration);
    _capacity = TextEditingController(text: '${widget.bus?.capacity ?? 45}');
    _active = widget.bus?.active ?? true;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final running =
        widget.bus != null &&
        app.operatorTrips.any((trip) => trip.busId == widget.bus!.id);
    return FleetFormPage(
      title: widget.bus == null ? 'Add bus' : 'Edit bus',
      saveLabel: widget.bus == null ? 'Add bus' : 'Save bus',
      formKey: _form,
      onSave: () async {
        final capacity = int.parse(_capacity.text.trim());
        if (widget.bus == null) {
          await app.createBus(_registration.text.trim(), capacity);
        } else {
          await app.updateBus(
            widget.bus!.id,
            registration: _registration.text.trim(),
            capacity: capacity,
            active: _active,
          );
        }
      },
      children: [
        const Text('Use the registration that passengers and crew recognise.'),
        const SizedBox(height: 24),
        TextFormField(
          controller: _registration,
          maxLength: 32,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Registration number',
            hintText: 'KL 07 AB 1234',
            prefixIcon: Icon(Icons.directions_bus_outlined),
          ),
          validator: requiredText,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _capacity,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Passenger capacity',
            prefixIcon: Icon(Icons.airline_seat_recline_normal_rounded),
          ),
          validator: (value) {
            final capacity = int.tryParse(value?.trim() ?? '');
            return capacity == null || capacity < 1 || capacity > 200
                ? 'Enter a number from 1 to 200'
                : null;
          },
        ),
        if (widget.bus != null) ...[
          const SizedBox(height: 24),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('In service'),
            subtitle: Text(
              running
                  ? 'Complete the running trip before taking this bus out of service.'
                  : 'Out-of-service buses cannot start new trips.',
            ),
            value: _active,
            onChanged: running
                ? null
                : (value) => setState(() => _active = value),
          ),
        ],
      ],
    );
  }

  @override
  void dispose() {
    _registration.dispose();
    _capacity.dispose();
    super.dispose();
  }
}
