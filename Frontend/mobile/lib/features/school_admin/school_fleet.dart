part of 'school_admin_screen.dart';

class _AdminFleet extends StatelessWidget {
  const _AdminFleet({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        'Every vehicle, accounted for.',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 12),
      const Text(
        'Draft registration, document review and operational approval are separate steps.',
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: () async => openPage(context, _VehicleWizard(state: state)),
        icon: const Icon(Icons.add),
        label: const Text('Register vehicle'),
      ),
      const SizedBox(height: 20),
      for (final bus in state.vehicles)
        _tile(
          context,
          Icons.directions_bus_outlined,
          bus.registration,
          '${bus.model} · ${bus.status}',
          _VehicleReview(state: state, id: bus.id),
        ),
    ],
  );
}

class _VehicleReview extends StatelessWidget {
  const _VehicleReview({required this.state, required this.id});
  final AppState state;
  final String id;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'Vehicle review',
    builder: (context) {
      final bus = state.vehicle(id);
      final issues = state.vehicleApprovalIssues(id);
      return [
        Text(
          bus.registration,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text('${bus.model} · ${bus.seats} seats'),
        const SizedBox(height: 12),
        StatusChip(bus.status),
        const SizedBox(height: 18),
        OutlinedButton(
          onPressed: () async =>
              openPage(context, _VehicleWizard(state: state, id: id)),
          child: const Text('Edit / continue five-stage registration'),
        ),
        const SectionHeading('Document records'),
        for (final type in state.mandatoryDocumentTypes) ...[
          Builder(
            builder: (context) {
              final doc = state.documents
                  .where((d) => d.vehicleId == id && d.name == type)
                  .firstOrNull;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        type,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      StatusChip(doc?.status ?? 'Not Uploaded'),
                      if (doc != null) ...[
                        const SizedBox(height: 6),
                        Text('Expires ${shortDate(doc.expiry)}'),
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () async => openPage(
                          context,
                          _DocumentSubmission(
                            state: state,
                            vehicleId: id,
                            type: type,
                          ),
                        ),
                        child: Text(
                          state.serverMode
                              ? 'Submit document record'
                              : 'Submit fictional document',
                        ),
                      ),
                      if (doc != null) ...[
                        TextButton(
                          onPressed: () async => openPage(
                            context,
                            DocumentDetailScreen(
                              state: state,
                              documentId: doc.id,
                            ),
                          ),
                          child: const Text('View attachment'),
                        ),
                        FilledButton(
                          onPressed: () async {
                            final reason = await _ask(context, 'Verify $type');
                            if (reason != null && context.mounted) {
                              _result(
                                context,
                                state.reviewVehicleDocument(
                                  doc.id,
                                  approve: true,
                                  reason: reason,
                                ),
                              );
                            }
                          },
                          child: const Text('Verify document'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final reason = await _ask(context, 'Reject $type');
                            if (reason != null && context.mounted) {
                              _result(
                                context,
                                state.reviewVehicleDocument(
                                  doc.id,
                                  approve: false,
                                  reason: reason,
                                ),
                              );
                            }
                          },
                          child: const Text('Reject with reason'),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
        const SectionHeading('Operational approval'),
        for (final issue in issues)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '• $issue',
              style: TextStyle(color: AppPalette.of(context).danger),
            ),
          ),
        FilledButton(
          onPressed: issues.isNotEmpty || bus.eligible
              ? null
              : () async => _result(
                  context,
                  state.approveVehicle(id),
                  success: 'Operational approval recorded.',
                ),
          child: Text(
            bus.eligible ? 'Operationally approved' : 'Approve for operation',
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'These are mock school records, not regulatory verification.',
          style: TextStyle(color: AppPalette.of(context).muted),
        ),
      ];
    },
  );
}

class _VehicleWizard extends StatefulWidget {
  const _VehicleWizard({required this.state, this.id});
  final AppState state;
  final String? id;
  @override
  State<_VehicleWizard> createState() => _VehicleWizardState();
}

class _VehicleWizardState extends State<_VehicleWizard> {
  late VehicleDraft draft;
  late Map<String, TextEditingController> fields;
  int stage = 0;
  static const labels = [
    'Vehicle details',
    'Documents',
    'Photographs',
    'Staff assignment',
    'Review',
  ];
  @override
  void initState() {
    super.initState();
    final old = widget.state.vehicleDrafts[widget.id];
    draft = VehicleDraft(
      id: old?.id ?? 'bus-${widget.state.vehicles.length + 1}',
      registration: old?.registration ?? '',
      manufacturer: old?.manufacturer ?? '',
      model: old?.model ?? '',
      year: old?.year ?? '2026',
      capacity: old?.capacity ?? 40,
      chassis: old?.chassis ?? '',
      engine: old?.engine ?? '',
      ownership: old?.ownership ?? 'School owned',
      driverId: old?.driverId ?? '',
      attendantId: old?.attendantId ?? '',
      photo: old?.photo ?? false,
      stage: old?.stage ?? 0,
    );
    stage = draft.stage;
    fields = {
      for (final entry in {
        'Registration number': draft.registration,
        'Manufacturer': draft.manufacturer,
        'Model': draft.model,
        'Manufacturing year': draft.year,
        'Seating capacity': '${draft.capacity}',
        'Chassis number': draft.chassis,
        'Engine number': draft.engine,
      }.entries)
        entry.key: TextEditingController(text: entry.value),
    };
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void sync() {
    draft.registration = fields['Registration number']!.text;
    draft.manufacturer = fields['Manufacturer']!.text;
    draft.model = fields['Model']!.text;
    draft.year = fields['Manufacturing year']!.text;
    draft.capacity = int.tryParse(fields['Seating capacity']!.text) ?? 0;
    draft.chassis = fields['Chassis number']!.text;
    draft.engine = fields['Engine number']!.text;
    draft.stage = stage;
  }

  Future<bool> save({bool submit = false}) async {
    sync();
    if (draft.capacity < 1 || draft.capacity > 100) {
      showFeedback(context, 'Choose a capacity from 1 to 100.');
      return false;
    }
    final error = await widget.state.saveVehicleDraft(draft, submit: submit);
    if (!mounted) return false;
    if (error != null) {
      showFeedback(context, error);
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => _AdminPage(
    state: widget.state,
    title: 'Register vehicle',
    builder: (context) => [
      Text(
        'Step ${stage + 1} of 5 · ${labels[stage]}',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 10),
      LinearProgressIndicator(value: (stage + 1) / 5),
      const SizedBox(height: 22),
      if (stage == 0) ...[
        for (final f in fields.entries)
          _field(
            f.value,
            f.key,
            keyboard:
                f.key == 'Seating capacity' || f.key == 'Manufacturing year'
                ? TextInputType.number
                : null,
          ),
        DropdownButtonFormField<String>(
          initialValue: draft.ownership,
          decoration: const InputDecoration(labelText: 'Ownership'),
          items: [
            for (final type in [
              'School owned',
              'Leased',
              'Contracted operator',
            ])
              DropdownMenuItem(value: type, child: Text(type)),
          ],
          onChanged: (v) async => setState(() => draft.ownership = v!),
        ),
      ],
      if (stage == 1) ...[
        const Text(
          'Use the bundled fictional certificates to simulate a document submission. Upload does not verify a record.',
        ),
        const SizedBox(height: 16),
        for (final type in widget.state.mandatoryDocumentTypes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(type),
            subtitle: Text(
              widget.state.documents
                      .where((d) => d.vehicleId == draft.id && d.name == type)
                      .firstOrNull
                      ?.status ??
                  'Not Uploaded',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async => openPage(
              context,
              _DocumentSubmission(
                state: widget.state,
                vehicleId: draft.id,
                type: type,
              ),
            ),
          ),
      ],
      if (stage == 2) ...[
        Image.asset('assets/school-buses.png', height: 180, fit: BoxFit.cover),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Use fictional identification photograph'),
          subtitle: const Text('Local sample image; no external upload.'),
          value: draft.photo,
          onChanged: (v) async => setState(() => draft.photo = v),
        ),
      ],
      if (stage == 3) ...[
        for (final role in [UserRole.driver, UserRole.attendant])
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: DropdownButtonFormField<String>(
              initialValue:
                  (role == UserRole.driver ? draft.driverId : draft.attendantId)
                      .isEmpty
                  ? null
                  : (role == UserRole.driver
                        ? draft.driverId
                        : draft.attendantId),
              isExpanded: true,
              decoration: InputDecoration(labelText: role.label),
              items: [
                for (final m in widget.state.staff.where((s) => s.role == role))
                  DropdownMenuItem(
                    value: m.id,
                    enabled: m.eligible,
                    child: Text(
                      '${m.name}${m.eligible ? '' : ' · Ineligible'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) async => setState(() {
                if (role == UserRole.driver) {
                  draft.driverId = v!;
                } else {
                  draft.attendantId = v!;
                }
              }),
            ),
          ),
        const Text(
          'Staff may be linked to multiple vehicles. Every scheduled trip checks conflicts independently.',
        ),
      ],
      if (stage == 4) ...[
        Text(
          draft.registration,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text('${draft.manufacturer} ${draft.model} · ${draft.capacity} seats'),
        const SizedBox(height: 12),
        Text('Photo: ${draft.photo ? 'Selected' : 'Not supplied'}'),
        const SizedBox(height: 12),
        Text(
          'Driver: ${widget.state.staff.where((m) => m.id == draft.driverId).firstOrNull?.name ?? 'Not assigned'}',
        ),
        Text(
          'Attendant: ${widget.state.staff.where((m) => m.id == draft.attendantId).firstOrNull?.name ?? 'Not assigned'}',
        ),
        const SizedBox(height: 18),
        const Text(
          'Submission creates an Under Review record. Final approval stays blocked until mandatory documents and staff eligibility pass.',
        ),
      ],
      const SizedBox(height: 24),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          OutlinedButton(
            onPressed: () async {
              if (await save()) {
                if (!context.mounted) return;
                showFeedback(context, 'Registration draft saved.');
                Navigator.pop(context);
              }
            },
            child: const Text('Save draft & close'),
          ),
          if (stage > 0)
            OutlinedButton(
              onPressed: () async => setState(() => stage--),
              child: const Text('Back'),
            ),
          FilledButton(
            onPressed: () async {
              if (stage == 0 &&
                  fields.values.any((c) => c.text.trim().isEmpty)) {
                showFeedback(
                  context,
                  'Complete the vehicle details or save an incomplete draft.',
                );
                return;
              }
              if (!await save(submit: stage == 4)) return;
              if (!context.mounted) return;
              if (stage == 4) {
                showFeedback(context, 'Submitted for school review.');
                Navigator.pop(context);
              } else {
                setState(() => stage++);
                draft.stage = stage;
                widget.state.vehicleDrafts[draft.id] = draft;
              }
            },
            child: Text(stage == 4 ? 'Submit for review' : 'Continue'),
          ),
        ],
      ),
    ],
  );
}

class _DocumentSubmission extends StatefulWidget {
  const _DocumentSubmission({
    required this.state,
    required this.vehicleId,
    required this.type,
  });
  final AppState state;
  final String vehicleId, type;
  @override
  State<_DocumentSubmission> createState() => _DocumentSubmissionState();
}

class _DocumentSubmissionState extends State<_DocumentSubmission> {
  final number = TextEditingController(text: 'LOCAL-DEMO-CERTIFICATE');
  DateTime expiry = DateTime(2028, 6, 30);
  @override
  void dispose() {
    number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AdminPage(
    state: widget.state,
    title: 'Submit ${widget.type}',
    builder: (context) => [
      const Text(
        'This action records a fictional attachment and a submitted review state. It does not certify compliance.',
      ),
      const SizedBox(height: 20),
      _field(number, 'Document number / reference'),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Expiry date'),
        subtitle: Text(shortDate(expiry)),
        trailing: const Icon(Icons.calendar_month_outlined),
        onTap: () async {
          final value = await showDatePicker(
            context: context,
            firstDate: widget.state.today,
            lastDate: DateTime(2035),
            initialDate: expiry,
          );
          if (value != null) setState(() => expiry = value);
        },
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () async {
          final error = await widget.state.submitVehicleDocument(
            widget.vehicleId,
            widget.type,
            number.text,
            expiry,
          );
          if (!context.mounted) return;
          _result(
            context,
            error,
            success:
                'Fictional document submitted; verification remains pending.',
          );
          if (error == null) Navigator.pop(context);
        },
        child: const Text('Submit fictional document for review'),
      ),
    ],
  );
}
