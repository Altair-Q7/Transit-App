part of 'manager_screens.dart';

class FleetScreen extends StatefulWidget {
  const FleetScreen({super.key, required this.state, this.embedded = false});
  final AppState state;
  final bool embedded;
  @override
  State<FleetScreen> createState() => _FleetScreenState();
}

class _FleetScreenState extends State<FleetScreen> {
  String query = '', filter = 'All';
  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final body = ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.embedded) ...[
          const SizedBox(height: 10),
          Text(
            'Fleet & vehicles',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'A clear view of every bus in your care.',
            style: TextStyle(fontSize: 11, color: AppPalette.of(context).muted),
          ),
          const SizedBox(height: 24),
        ],
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            hintText: 'Search registration or model',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: ['All', 'Operational', 'Restricted']
              .map(
                (v) => ChoiceChip(
                  label: Text(v, style: const TextStyle(fontSize: 11)),
                  selected: filter == v,
                  onSelected: (_) => setState(() => filter = v),
                  selectedColor: AppColors.yellow,
                  showCheckmark: false,
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 18),
        ...s.vehicles
            .where(
              (v) =>
                  (filter == 'All' || v.status == filter) &&
                  '${v.registration} ${v.name} ${v.model}'
                      .toLowerCase()
                      .contains(query.toLowerCase()),
            )
            .map(
              (v) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SurfaceCard(
                  onTap: () => openPage(
                    context,
                    VehicleDetailScreen(state: s, vehicleId: v.id),
                  ),
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                        child: SizedBox(
                          height: 130,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                'assets/${const ['bus-1', 'bus-2', 'bus-3'].contains(v.id) ? v.id : 'bus-1'}.png',
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                              ),
                              Positioned(
                                left: 14,
                                top: 14,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    v.name,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(17),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    v.registration,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 19,
                                  color: AppPalette.of(context).muted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${v.model} · ${v.seats} seats',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppPalette.of(context).muted,
                              ),
                            ),
                            const SizedBox(height: 12),
                            StatusChip(v.status),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        const SizedBox(height: 8),
        Text(
          'Vehicle registration and final operational approval are handled by the School Administrator.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10,
            color: AppPalette.of(context).muted,
            height: 1.8,
          ),
        ),
      ],
    );
    return widget.embedded || WorkspacePageScope.embeddedOf(context)
        ? body
        : Scaffold(
            appBar: AppBar(title: const Text('Fleet & vehicles')),
            body: body,
          );
  }
}

class VehicleDetailScreen extends StatelessWidget {
  const VehicleDetailScreen({
    super.key,
    required this.state,
    required this.vehicleId,
  });
  final AppState state;
  final String vehicleId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final v = state.vehicle(vehicleId);
      return AppPage(
        title: v.name,
        subtitle: v.registration,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.asset(
              'assets/${const ['bus-1', 'bus-2', 'bus-3'].contains(v.id) ? v.id : 'bus-1'}.png',
              height: 180,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  v.model,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              StatusChip(v.status),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${v.seats} seats · School-owned demonstration vehicle',
            style: TextStyle(fontSize: 11, color: AppPalette.of(context).muted),
          ),
          const SizedBox(height: 22),
          SurfaceCard(
            child: Row(
              children: [
                Expanded(
                  child: _stat(
                    context,
                    '${v.odometer} km',
                    'Odometer',
                    Icons.speed_rounded,
                  ),
                ),
                Expanded(
                  child: _stat(
                    context,
                    '${v.fuelPercent}%',
                    'Fuel estimate',
                    Icons.local_gas_station_outlined,
                  ),
                ),
              ],
            ),
          ),
          if (!v.eligible) ...[
            const SizedBox(height: 16),
            SurfaceCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: AppPalette.of(context).danger,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Restricted from new assignments and trip initiation. Renew the required documents and obtain school verification and final approval.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.8,
                        color: AppPalette.of(context).danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SectionHeading('Associated team'),
          ...state.staff
              .where((m) => m.vehicleIds.contains(vehicleId))
              .map(
                (m) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _StaffCard(member: m),
                ),
              ),
          SectionHeading(
            'Vehicle documents',
            action: 'View all',
            onAction: () => openPage(
              context,
              DocumentsScreen(state: state, vehicleId: vehicleId),
            ),
          ),
          ...state.documents
              .where((d) => d.vehicleId == vehicleId)
              .map((d) => DocumentTile(state: state, document: d)),
          SectionHeading(
            'Operational records',
            action: 'Add record',
            onAction: () => openPage(
              context,
              MaintenanceFormScreen(state: state, vehicleId: vehicleId),
            ),
          ),
          ...state.maintenance
              .where((m) => m.vehicleId == vehicleId)
              .map((m) => _MaintenanceTile(state: state, record: m)),
        ],
      );
    },
  );
  Widget _stat(
    BuildContext context,
    String value,
    String label,
    IconData icon,
  ) => Column(
    children: [
      Icon(icon, color: AppPalette.of(context).warning),
      const SizedBox(height: 10),
      Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      Text(
        label,
        style: TextStyle(fontSize: 10, color: AppPalette.of(context).muted),
      ),
    ],
  );
}

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key, required this.state});
  final AppState state;
  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  UserRole role = UserRole.driver;
  String query = '';
  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Transport team',
    subtitle: 'School-verified people behind every journey.',
    children: [
      TextField(
        onChanged: (v) => setState(() => query = v),
        decoration: const InputDecoration(
          hintText: 'Search team member',
          prefixIcon: Icon(Icons.search),
        ),
      ),
      const SizedBox(height: 12),
      SegmentedButton<UserRole>(
        segments: const [
          ButtonSegment(value: UserRole.driver, label: Text('Drivers')),
          ButtonSegment(value: UserRole.attendant, label: Text('Attendants')),
        ],
        selected: {role},
        onSelectionChanged: (v) => setState(() => role = v.first),
      ),
      const SizedBox(height: 20),
      ...widget.state.staff
          .where(
            (m) =>
                m.role == role &&
                m.name.toLowerCase().contains(query.toLowerCase()),
          )
          .map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SurfaceCard(
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  isScrollControlled: true,
                  builder: (context) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          StatusChip(m.status),
                          const SizedBox(height: 20),
                          Text(
                            '${m.role.label} · ${m.phone}\n${m.licence}',
                            style: const TextStyle(fontSize: 12, height: 1.9),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Vehicle associations: ${m.vehicleIds.map((id) => widget.state.vehicle(id).name).join(', ')}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Staff accounts and verification are managed by the School Administrator. Eligible staff can be assigned through trip scheduling.',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppPalette.of(context).muted,
                              height: 1.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                child: _StaffCard(member: m, inside: true),
              ),
            ),
          ),
      const SizedBox(height: 12),
      Text(
        'Multiple vehicle associations are supported. Staff cannot be assigned to overlapping trips or multiple active trips.',
        style: TextStyle(
          fontSize: 10,
          color: AppPalette.of(context).muted,
          height: 1.8,
        ),
      ),
    ],
  );
}

class _StaffCard extends StatelessWidget {
  const _StaffCard({required this.member, this.inside = false});
  final StaffMember member;
  final bool inside;
  @override
  Widget build(BuildContext context) {
    final content = Row(
      children: [
        CircleAvatar(
          backgroundColor: AppPalette.of(context).surfaceMuted,
          child: Text(
            member.name.split(' ').map((e) => e[0]).take(2).join(),
            style: TextStyle(
              color: AppPalette.of(context).text,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                member.role.label,
                style: TextStyle(
                  fontSize: 10,
                  color: AppPalette.of(context).muted,
                ),
              ),
            ],
          ),
        ),
        StatusChip(member.status),
      ],
    );
    return inside
        ? content
        : SurfaceCard(padding: const EdgeInsets.all(14), child: content);
  }
}
