part of 'manager_screens.dart';

class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key, required this.state});
  final AppState state;
  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  bool history = false;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) => AppPage(
      title: 'A little care, every day',
      subtitle: 'Servicing, fuel, repairs and inspection records.',
      actions: [
        IconButton(
          tooltip: 'Add record',
          onPressed: () async =>
              openPage(context, MaintenanceFormScreen(state: widget.state)),
          icon: const Icon(Icons.add_rounded),
        ),
      ],
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Open & upcoming')),
            ButtonSegment(value: true, label: Text('History')),
          ],
          selected: {history},
          onSelectionChanged: (v) async => setState(() => history = v.first),
        ),
        const SizedBox(height: 20),
        if (widget.state.maintenance
            .where((m) => m.complete == history)
            .isEmpty)
          const EmptyState(
            title: 'Looking good',
            message: 'No records in this view.',
          ),
        ...widget.state.maintenance
            .where((m) => m.complete == history)
            .map((m) => _MaintenanceTile(state: widget.state, record: m)),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () async =>
              openPage(context, MaintenanceFormScreen(state: widget.state)),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Log fleet record'),
        ),
      ],
    ),
  );
}

class _MaintenanceTile extends StatelessWidget {
  const _MaintenanceTile({required this.state, required this.record});
  final AppState state;
  final MaintenanceRecord record;
  @override
  Widget build(BuildContext context) {
    final m = record;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  m.type == 'Fuel'
                      ? Icons.local_gas_station_outlined
                      : m.type == 'Inspection'
                      ? Icons.fact_check_outlined
                      : Icons.build_outlined,
                  color: AppPalette.of(context).warning,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    state.vehicle(m.vehicleId).name,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppPalette.of(context).muted,
                    ),
                  ),
                ),
                StatusChip(
                  m.complete
                      ? 'Completed'
                      : m.date.isBefore(state.today)
                      ? 'Overdue'
                      : 'Scheduled',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              m.title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              m.description,
              style: TextStyle(
                fontSize: 11,
                color: AppPalette.of(context).muted,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    shortDate(m.date),
                    style: TextStyle(
                      fontSize: 10,
                      color: AppPalette.of(context).muted,
                    ),
                  ),
                ),
                Text(
                  '₹${m.cost.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (!m.complete) ...[
              const Divider(),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () async {
                    await state.completeMaintenance(m.id);
                    if (!context.mounted) return;
                    showFeedback(
                      context,
                      state.serverMode && state.serverError != null
                          ? state.serverError!
                          : 'Record completed. Vehicle approval remains with the school.',
                    );
                  },
                  child: const Text('Mark work completed'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class MaintenanceFormScreen extends StatefulWidget {
  const MaintenanceFormScreen({super.key, required this.state, this.vehicleId});
  final AppState state;
  final String? vehicleId;
  @override
  State<MaintenanceFormScreen> createState() => _MaintenanceFormScreenState();
}

class _MaintenanceFormScreenState extends State<MaintenanceFormScreen> {
  late String vehicleId;
  String type = 'Service', error = '';
  bool passed = true;
  DateTime date = DateTime.now();
  final title = TextEditingController(),
      description = TextEditingController(),
      cost = TextEditingController(),
      litres = TextEditingController(),
      odometer = TextEditingController();
  @override
  void initState() {
    super.initState();
    date = widget.state.today;
    vehicleId = widget.vehicleId ?? widget.state.vehicles.first.id;
    odometer.text = '${widget.state.vehicle(vehicleId).odometer}';
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    cost.dispose();
    litres.dispose();
    odometer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Log fleet record',
    subtitle: 'Keep the next journey ready for the road.',
    children: [
      DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: vehicleId,
        decoration: const InputDecoration(labelText: 'Vehicle'),
        items: widget.state.vehicles
            .map(
              (v) => DropdownMenuItem(
                value: v.id,
                child: Text(
                  '${v.name} · ${v.registration}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            )
            .toList(),
        onChanged: (v) async => setState(() {
          vehicleId = v!;
          odometer.text = '${widget.state.vehicle(v).odometer}';
        }),
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: type,
        decoration: const InputDecoration(labelText: 'Record type'),
        items: [
          'Service',
          'Repair',
          'Fuel',
          'Odometer',
          'Inspection',
        ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
        onChanged: (v) async => setState(() => type = v!),
      ),
      const SizedBox(height: 16),
      if (type == 'Service' || type == 'Repair') ...[
        TextField(
          controller: title,
          decoration: const InputDecoration(labelText: 'Work title'),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: date,
              firstDate: widget.state.today.subtract(const Duration(days: 365)),
              lastDate: widget.state.today.add(const Duration(days: 365)),
            );
            if (d != null) setState(() => date = d);
          },
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text('Record date · ${shortDate(date)}'),
        ),
        const SizedBox(height: 16),
      ],
      if (type == 'Fuel') ...[
        TextField(
          controller: litres,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Fuel quantity · litres',
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (type == 'Fuel' || type == 'Service' || type == 'Repair') ...[
        TextField(
          controller: cost,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Cost · ₹'),
        ),
        const SizedBox(height: 16),
      ],
      if (type == 'Fuel' || type == 'Odometer') ...[
        TextField(
          controller: odometer,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Odometer · km'),
        ),
        const SizedBox(height: 16),
      ],
      if (type == 'Inspection') ...[
        SwitchListTile(
          value: passed,
          onChanged: (v) async => setState(() => passed = v),
          title: const Text(
            'Inspection passed',
            style: TextStyle(fontSize: 13),
          ),
          subtitle: const Text(
            'A failed inspection restricts new trips.',
            style: TextStyle(fontSize: 10),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (type != 'Odometer')
        TextField(
          controller: description,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: type == 'Inspection'
                ? 'Checklist findings / defects'
                : 'Work details / notes',
            alignLabelWithHint: true,
          ),
        ),
      const SizedBox(height: 24),
      if (error.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            error,
            style: TextStyle(
              fontSize: 11,
              color: AppPalette.of(context).danger,
            ),
          ),
        ),
      FilledButton.icon(
        onPressed: _save,
        icon: const Icon(Icons.check_rounded, size: 18),
        label: const Text('Save record'),
      ),
      const SizedBox(height: 12),
      Text(
        'Records remain in the local demo. Completing maintenance does not automatically verify documents or approve a vehicle.',
        style: TextStyle(
          fontSize: 10,
          color: AppPalette.of(context).muted,
          height: 1.8,
        ),
      ),
    ],
  );
  Future<void> _save() async {
    final s = widget.state;
    String? e;
    if (type == 'Odometer') {
      final n = int.tryParse(odometer.text);
      e = n == null
          ? 'Enter a valid odometer reading.'
          : await s.recordOdometer(vehicleId, n);
      if (!mounted) return;
    } else if (type == 'Fuel') {
      final l = double.tryParse(litres.text), c = double.tryParse(cost.text);
      final o = int.tryParse(odometer.text);
      e = l == null || c == null || o == null
          ? 'Enter valid fuel, cost and odometer values.'
          : await s.recordFuel(vehicleId, litres: l, cost: c, odometer: o);
      if (!mounted) return;
    } else if (type == 'Inspection') {
      e = await s.recordInspection(
        vehicleId,
        details: description.text,
        passed: passed,
      );
      if (!mounted) return;
    } else {
      final c = double.tryParse(cost.text);
      if (title.text.trim().isEmpty ||
          description.text.trim().isEmpty ||
          c == null ||
          c < 0) {
        e = 'Enter a title, description and valid cost.';
      } else {
        await s.addMaintenance(
          MaintenanceRecord(
            id: 'MNT-${DateTime.now().microsecondsSinceEpoch}',
            vehicleId: vehicleId,
            title: title.text.trim(),
            date: date,
            type: type,
            description: description.text.trim(),
            cost: c,
          ),
        );
        if (!mounted) return;
      }
    }
    if (!mounted) return;
    e ??= s.serverMode ? s.serverError : null;
    if (e != null) {
      setState(() => error = e!);
      return;
    }
    Navigator.pop(context);
    showFeedback(context, 'Fleet record saved.');
  }
}
