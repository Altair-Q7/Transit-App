part of 'manager_screens.dart';

class ManagerIncidentsScreen extends StatefulWidget {
  const ManagerIncidentsScreen({super.key, required this.state});
  final AppState state;
  @override
  State<ManagerIncidentsScreen> createState() => _ManagerIncidentsScreenState();
}

class _ManagerIncidentsScreenState extends State<ManagerIncidentsScreen> {
  bool resolved = false;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) => AppPage(
      title: 'Incidents & updates',
      subtitle: 'Coordinate a response. Keep families informed.',
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Open')),
            ButtonSegment(value: true, label: Text('Resolved')),
          ],
          selected: {resolved},
          onSelectionChanged: (v) async => setState(() => resolved = v.first),
        ),
        const SizedBox(height: 20),
        if (widget.state.incidents.where((i) => i.resolved == resolved).isEmpty)
          EmptyState(
            title: resolved
                ? 'No resolved reports yet'
                : 'A calm start to the day',
            message: resolved
                ? 'Resolved reports retain their original details.'
                : 'No open incidents. Operational reports will appear here.',
            icon: Icons.shield_outlined,
          ),
        ...widget.state.incidents
            .where((i) => i.resolved == resolved)
            .map(
              (i) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${i.id} · ${i.type}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          StatusChip(i.resolved ? 'Resolved' : 'Open'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        i.description,
                        style: const TextStyle(fontSize: 12, height: 1.8),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${widget.state.vehicle(widget.state.trip(i.tripId).vehicleId).name} · ${i.tripId}\nReported by ${i.reporter}\n${shortDate(i.time)} · ${timeLabel(i.time)}',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppPalette.of(context).muted,
                          height: 1.8,
                        ),
                      ),
                      if (i.resolved) ...[
                        const Divider(),
                        Text(
                          'Resolution: ${i.resolution}',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppPalette.of(context).success,
                            height: 1.8,
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () async => _resolve(context, i),
                            child: const Text('Record resolution'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () async =>
              openPage(context, ManagerIncidentForm(state: widget.state)),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Report an operational update'),
        ),
      ],
    ),
  );
  Future<void> _resolve(BuildContext context, Incident i) async {
    final input = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('How was it resolved?'),
        content: TextField(
          controller: input,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Resolution details',
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (input.text.trim().isNotEmpty) {
                Navigator.pop(context, input.text.trim());
              }
            },
            child: const Text('Resolve incident'),
          ),
        ],
      ),
    );
    input.dispose();
    if (result != null) {
      final e = await widget.state.resolveIncident(i.id, result);
      if (!context.mounted) return;
      if (context.mounted) {
        showFeedback(
          context,
          e ?? 'Resolution recorded and affected families updated.',
        );
      }
    }
  }
}

class ManagerIncidentForm extends StatefulWidget {
  const ManagerIncidentForm({super.key, required this.state, this.tripId});
  final AppState state;
  final String? tripId;
  @override
  State<ManagerIncidentForm> createState() => _ManagerIncidentFormState();
}

class _ManagerIncidentFormState extends State<ManagerIncidentForm> {
  late String tripId;
  String type = 'Delayed', error = '';
  final message = TextEditingController(),
      delay = TextEditingController(text: '10');
  @override
  void initState() {
    super.initState();
    tripId =
        widget.tripId ?? widget.state.trips.firstWhere((t) => !t.finished).id;
  }

  @override
  void dispose() {
    message.dispose();
    delay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Share an update',
    subtitle: 'Operational updates reach only the affected families.',
    children: [
      DropdownButtonFormField<String>(
        initialValue: tripId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Trip'),
        items: widget.state.trips
            .where((t) => !t.finished)
            .map(
              (t) => DropdownMenuItem(
                value: t.id,
                child: Text(
                  '${t.id} · ${widget.state.vehicle(t.vehicleId).name}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            )
            .toList(),
        onChanged: (v) async => setState(() => tripId = v!),
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<String>(
        initialValue: type,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Update category'),
        items: [
          'Delayed',
          'Stuck in traffic',
          'Breakdown',
          'Route diversion',
          'Trip interrupted',
          'Mechanical warning',
        ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
        onChanged: (v) async => setState(() => type = v!),
      ),
      const SizedBox(height: 16),
      if (type == 'Delayed' || type == 'Stuck in traffic') ...[
        TextField(
          controller: delay,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Estimated additional delay · minutes',
          ),
        ),
        const SizedBox(height: 16),
      ],
      TextField(
        controller: message,
        maxLines: 5,
        decoration: const InputDecoration(
          labelText: 'What should families know?',
          alignLabelWithHint: true,
        ),
      ),
      const SizedBox(height: 18),
      Text(
        'Updates are estimates, not guaranteed arrival times. No external SMS or push notification is sent by this demonstration.',
        style: TextStyle(
          color: AppPalette.of(context).muted,
          fontSize: 10,
          height: 1.8,
        ),
      ),
      const SizedBox(height: 22),
      if (error.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            error,
            style: TextStyle(
              color: AppPalette.of(context).danger,
              fontSize: 11,
            ),
          ),
        ),
      FilledButton.icon(
        onPressed: () async {
          final minutes = type == 'Delayed' || type == 'Stuck in traffic'
              ? int.tryParse(delay.text)
              : 0;
          if (minutes == null || minutes < 0) {
            setState(() => error = 'Enter a valid delay estimate.');
            return;
          }
          final e = await widget.state.reportIncident(
            tripId: tripId,
            type: type,
            description: message.text,
            delayMinutes: minutes,
          );
          if (!context.mounted) return;
          if (e != null) {
            setState(() => error = e);
            return;
          }
          Navigator.pop(context);
          showFeedback(
            context,
            'Update recorded in affected families’ demo inboxes.',
          );
        },
        icon: const Icon(Icons.send_outlined, size: 18),
        label: const Text('Publish trip update'),
      ),
    ],
  );
}
