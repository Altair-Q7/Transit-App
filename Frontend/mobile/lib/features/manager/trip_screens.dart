part of 'manager_screens.dart';

class ManagerTripsScreen extends StatefulWidget {
  const ManagerTripsScreen({
    super.key,
    required this.state,
    this.embedded = false,
  });
  final AppState state;
  final bool embedded;
  @override
  State<ManagerTripsScreen> createState() => _ManagerTripsScreenState();
}

class _ManagerTripsScreenState extends State<ManagerTripsScreen> {
  String filter = 'Today';
  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final list =
        s.trips
            .where(
              (t) => filter == 'History'
                  ? t.finished
                  : filter == 'Active'
                  ? t.tracking
                  : DateUtils.isSameDay(t.startTime, s.today) && !t.finished,
            )
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final body = ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.embedded) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Trips & operations',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              IconButton(
                tooltip: 'Schedule a trip',
                onPressed: () async =>
                    openPage(context, TripFormScreen(state: s)),
                icon: Icon(
                  Icons.add_circle_rounded,
                  color: AppPalette.of(context).warning,
                  size: 30,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'The right people, the right bus, the right time.',
            style: TextStyle(fontSize: 11, color: AppPalette.of(context).muted),
          ),
          const SizedBox(height: 24),
        ],
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.calendar_today_outlined, size: 16),
                const SizedBox(width: 10),
                Text(
                  shortDate(s.today),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const DemoPill(),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          children: ['Today', 'Active', 'History']
              .map(
                (v) => ChoiceChip(
                  label: Text(v),
                  selected: filter == v,
                  onSelected: (_) => setState(() => filter = v),
                  showCheckmark: false,
                  selectedColor: AppColors.yellow,
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 20),
        if (list.isEmpty)
          const EmptyState(
            title: 'Room for the next journey',
            message: 'No trips in this view.',
          ),
        ...list.map(
          (t) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ManagerTripCard(state: s, trip: t),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () async => openPage(context, TripFormScreen(state: s)),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Schedule a trip'),
        ),
      ],
    );
    return widget.embedded || WorkspacePageScope.embeddedOf(context)
        ? body
        : Scaffold(
            appBar: AppBar(title: const Text('Trip operations')),
            body: body,
          );
  }
}

class ManagerTripCard extends StatelessWidget {
  const ManagerTripCard({super.key, required this.state, required this.trip});
  final AppState state;
  final DemoTrip trip;
  @override
  Widget build(BuildContext context) {
    final r = state.routeForTrip(trip);
    return SurfaceCard(
      onTap: () async => openPage(
        context,
        ManagerTripDetailScreen(state: state, tripId: trip.id),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.yellow.withValues(alpha: .2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  r.code,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  trip.title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              StatusChip(trip.status.label),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            r.name,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Icon(
                Icons.access_time_rounded,
                size: 13,
                color: AppPalette.of(context).muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${timeLabel(trip.startTime)} – ${timeLabel(trip.endTime)}',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppPalette.of(context).muted,
                  ),
                ),
              ),
              Text(
                state.vehicle(trip.vehicleId).name,
                style: TextStyle(
                  fontSize: 10,
                  color: AppPalette.of(context).muted,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: AppPalette.of(context).muted,
                size: 19,
              ),
            ],
          ),
          if (state.assignmentError(trip) != null && !trip.finished) ...[
            const SizedBox(height: 10),
            Text(
              'Eligibility check required',
              style: TextStyle(
                color: AppPalette.of(context).danger,
                fontSize: 9,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ManagerTripDetailScreen extends StatelessWidget {
  const ManagerTripDetailScreen({
    super.key,
    required this.state,
    required this.tripId,
  });
  final AppState state;
  final String tripId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final t = state.trip(tripId),
          r = state.routeForTrip(t),
          v = state.vehicle(t.vehicleId);
      final issue = state.assignmentError(t);
      return AppPage(
        title: t.title,
        subtitle: '${t.id} · ${shortDate(t.startTime)}',
        children: [
          Row(
            children: [
              StatusChip(t.status.label),
              const SizedBox(width: 8),
              if (t.recurring) const StatusChip('Recurring'),
            ],
          ),
          const SizedBox(height: 22),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 14),
                Text(
                  '${timeLabel(t.startTime)} – ${timeLabel(t.endTime)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${v.name} · ${v.registration}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppPalette.of(context).muted,
                  ),
                ),
                const SizedBox(height: 14),
                StatusChip(t.operationalStatus),
              ],
            ),
          ),
          if (issue != null && !t.finished) ...[
            const SizedBox(height: 16),
            SurfaceCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: AppPalette.of(context).danger,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      issue,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppPalette.of(context).danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SectionHeading('The people behind this journey'),
          _StaffCard(member: state.member(t.driverId)),
          const SizedBox(height: 10),
          _StaffCard(member: state.member(t.attendantId)),
          const SectionHeading('Independent confirmations'),
          SurfaceCard(
            child: Column(
              children: [
                _check(context, 'Driver presence', t.driverConfirmed),
                _check(context, 'Attendant presence', t.attendantConfirmed),
                const Divider(),
                _check(context, 'Driver completion', t.driverCompletion),
                _check(context, 'Attendant completion', t.attendantCompletion),
              ],
            ),
          ),
          if (t.status == TripStatus.completionPending) ...[
            const SizedBox(height: 14),
            Text(
              'Waiting for the assigned attendant’s completion confirmation. Only a School Administrator may resolve a missing confirmation.',
              style: TextStyle(
                color: AppPalette.of(context).warning,
                fontSize: 11,
                height: 1.8,
              ),
            ),
          ],
          const SectionHeading('Route stops'),
          SurfaceCard(
            child: Column(
              children: r.stops
                  .asMap()
                  .entries
                  .map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: AppColors.yellow.withValues(
                              alpha: .18,
                            ),
                            child: Text(
                              '${e.key + 1}',
                              style: TextStyle(
                                fontSize: 9,
                                color: AppPalette.of(context).text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              e.value.name,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          Text(
                            e.value.time,
                            style: TextStyle(
                              fontSize: 9,
                              color: AppPalette.of(context).muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          if (t.notes.isNotEmpty) ...[
            const SectionHeading('Trip notes'),
            ...t.notes.map(
              (n) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SurfaceCard(
                  child: Text(n, style: const TextStyle(fontSize: 11)),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          if (t.status == TripStatus.scheduled ||
              t.status == TripStatus.ready) ...[
            FilledButton.icon(
              onPressed: () async =>
                  openPage(context, TripFormScreen(state: state, tripId: t.id)),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit trip & assignments'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Cancel this trip?'),
                    content: const Text(
                      'Affected families will receive an in-app demo notification. The trip record will remain in history.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () async => Navigator.pop(context, false),
                        child: const Text('Keep trip'),
                      ),
                      FilledButton(
                        onPressed: () async => Navigator.pop(context, true),
                        child: const Text('Cancel trip'),
                      ),
                    ],
                  ),
                );
                if (yes == true) {
                  final e = await state.cancelTrip(t.id);
                  if (!context.mounted) return;
                  if (context.mounted) {
                    showFeedback(context, e ?? 'Trip cancelled.');
                  }
                }
              },
              child: const Text('Cancel upcoming trip'),
            ),
          ],
          if (!t.finished) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async => openPage(
                context,
                ManagerIncidentForm(state: state, tripId: t.id),
              ),
              icon: const Icon(Icons.report_problem_outlined, size: 17),
              label: const Text('Report an operational update'),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'The assigned driver and attendant each confirm from their own account. Fleet Managers cannot confirm or complete a trip on their behalf.',
            style: TextStyle(
              fontSize: 10,
              color: AppPalette.of(context).muted,
              height: 1.8,
            ),
          ),
        ],
      );
    },
  );
  Widget _check(BuildContext context, String label, bool done) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Icon(
          done
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          color: done
              ? AppPalette.of(context).success
              : AppPalette.of(context).muted,
          size: 19,
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 11))),
        Text(
          done ? 'Confirmed' : 'Waiting',
          style: TextStyle(
            color: done
                ? AppPalette.of(context).success
                : AppPalette.of(context).muted,
            fontSize: 10,
          ),
        ),
      ],
    ),
  );
}

class TripFormScreen extends StatefulWidget {
  const TripFormScreen({super.key, required this.state, this.tripId});
  final AppState state;
  final String? tripId;
  @override
  State<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends State<TripFormScreen> {
  late String routeId, vehicleId, driverId, attendantId;
  DateTime date = DateTime.now(),
      until = DateTime.now().add(const Duration(days: 7));
  TimeOfDay departure = const TimeOfDay(hour: 9, minute: 0),
      arrival = const TimeOfDay(hour: 10, minute: 0);
  bool recurring = false;
  String error = '';
  final title = TextEditingController(text: 'Special trip');
  final Set<int> weekdays = {1, 2, 3, 4, 5};
  @override
  void initState() {
    super.initState();
    date = widget.state.today;
    until = date.add(const Duration(days: 7));
    final t = widget.tripId == null ? null : widget.state.trip(widget.tripId!);
    routeId = t?.routeId ?? 'route-1';
    vehicleId = t?.vehicleId ?? 'bus-1';
    driverId = t?.driverId ?? 'driver-1';
    attendantId = t?.attendantId ?? 'attendant-1';
    if (t != null) {
      date = t.startTime;
      departure = TimeOfDay.fromDateTime(t.startTime);
      arrival = TimeOfDay.fromDateTime(t.endTime);
      title.text = t.title;
    }
  }

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return AppPage(
      title: widget.tripId == null
          ? 'Plan the next journey'
          : 'Edit this journey',
      subtitle: 'Every trip needs an eligible vehicle, driver and attendant.',
      children: [
        TextField(
          controller: title,
          decoration: const InputDecoration(labelText: 'Trip name'),
        ),
        const SizedBox(height: 16),
        _dropdown(
          'Route',
          routeId,
          s.routes.map((r) => (r.id, '${r.code} · ${r.name}')).toList(),
          (v) => setState(() => routeId = v),
        ),
        const SizedBox(height: 16),
        _dropdown(
          'Vehicle',
          vehicleId,
          s.vehicles.map((v) => (v.id, '${v.name} · ${v.status}')).toList(),
          (v) => setState(() => vehicleId = v),
        ),
        const SizedBox(height: 16),
        _dropdown(
          'Assigned driver',
          driverId,
          s.staff
              .where((m) => m.role == UserRole.driver)
              .map((m) => (m.id, '${m.name} · ${m.status}'))
              .toList(),
          (v) => setState(() => driverId = v),
        ),
        const SizedBox(height: 16),
        _dropdown(
          'Assigned attendant',
          attendantId,
          s.staff
              .where((m) => m.role == UserRole.attendant)
              .map((m) => (m.id, '${m.name} · ${m.status}'))
              .toList(),
          (v) => setState(() => attendantId = v),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: date,
              firstDate: widget.state.today.subtract(const Duration(days: 1)),
              lastDate: widget.state.today.add(const Duration(days: 365)),
            );
            if (d != null) setState(() => date = d);
          },
          icon: const Icon(Icons.calendar_month_outlined, size: 18),
          label: Text(shortDate(date)),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: departure,
                  );
                  if (t != null) setState(() => departure = t);
                },
                child: Text(
                  'From ${departure.format(context)}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: arrival,
                  );
                  if (t != null) setState(() => arrival = t);
                },
                child: Text(
                  'To ${arrival.format(context)}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
        if (widget.tripId == null) ...[
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: recurring,
            onChanged: (v) async => setState(() => recurring = v),
            title: const Text(
              'Repeat this schedule',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            subtitle: const Text(
              'Generate individual trips for selected weekdays',
              style: TextStyle(fontSize: 10),
            ),
          ),
          if (recurring) ...[
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: List.generate(
                7,
                (i) => FilterChip(
                  label: Text(
                    const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i],
                    style: const TextStyle(fontSize: 10),
                  ),
                  selected: weekdays.contains(i + 1),
                  showCheckmark: false,
                  onSelected: (v) => setState(
                    () => v ? weekdays.add(i + 1) : weekdays.remove(i + 1),
                  ),
                  selectedColor: AppColors.yellow,
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: until.isBefore(date) ? date : until,
                  firstDate: date,
                  lastDate: date.add(const Duration(days: 31)),
                );
                if (d != null) setState(() => until = d);
              },
              icon: const Icon(Icons.event_repeat_rounded, size: 18),
              label: Text('Repeat until ${shortDate(until)}'),
            ),
          ],
        ],
        const SizedBox(height: 20),
        if (error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              error,
              style: TextStyle(
                color: AppPalette.of(context).danger,
                fontSize: 11,
                height: 1.7,
              ),
            ),
          ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: Text(
            widget.tripId == null
                ? 'Create trip schedule'
                : 'Save trip changes',
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Staff and vehicles may have multiple trips per day. Overlapping assignments and ineligible resources are blocked. Completed history is preserved.',
          style: TextStyle(
            fontSize: 10,
            color: AppPalette.of(context).muted,
            height: 1.8,
          ),
        ),
      ],
    );
  }

  Widget _dropdown(
    String label,
    String selected,
    List<(String, String)> values,
    ValueChanged<String> changed,
  ) => DropdownButtonFormField<String>(
    initialValue: selected,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: values
        .map(
          (v) => DropdownMenuItem(
            value: v.$1,
            child: Text(
              v.$2,
              style: const TextStyle(fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        )
        .toList(),
    onChanged: (v) async => changed(v!),
  );
  Future<void> _save() async {
    if (title.text.trim().isEmpty) {
      setState(() => error = 'Give this journey a name.');
      return;
    }
    final start = DateTime(
          date.year,
          date.month,
          date.day,
          departure.hour,
          departure.minute,
        ),
        end = DateTime(
          date.year,
          date.month,
          date.day,
          arrival.hour,
          arrival.minute,
        );
    final value = DemoTrip(
      id: widget.tripId ?? 'TRP-${DateTime.now().millisecondsSinceEpoch}',
      routeId: routeId,
      vehicleId: vehicleId,
      driverId: driverId,
      attendantId: attendantId,
      title: title.text.trim(),
      startTime: start,
      endTime: end,
      recurring: recurring,
    );
    final e = recurring && widget.tripId == null
        ? await widget.state.saveRecurringTrips(value, until, weekdays)
        : await widget.state.saveTrip(value, editingId: widget.tripId);
    if (!mounted) return;
    if (e != null) {
      setState(() => error = e);
      return;
    }
    Navigator.pop(context);
    showFeedback(
      context,
      recurring ? 'Recurring trip instances created.' : 'Trip schedule saved.',
    );
  }
}
