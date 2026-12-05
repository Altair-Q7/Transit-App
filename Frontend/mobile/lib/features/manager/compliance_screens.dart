part of 'manager_screens.dart';

class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key, required this.state, this.vehicleId});
  final AppState state;
  final String? vehicleId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => AppPage(
      title: 'Documents & compliance',
      subtitle: 'A clear record. A safer fleet.',
      children: [
        SurfaceCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: 27,
                backgroundColor: AppPalette.of(context).successSurface,
                child: Icon(
                  Icons.verified_user_outlined,
                  color: AppPalette.of(context).success,
                  size: 29,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Operational readiness',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${state.vehicles.where((v) => v.eligible).length} of ${state.vehicles.length} vehicles operational',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppPalette.of(context).muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: state.vehicles.isEmpty
                          ? 0
                          : state.vehicles.where((v) => v.eligible).length /
                                state.vehicles.length,
                      color: AppPalette.of(context).success,
                      backgroundColor: AppPalette.of(context).successSurface,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Checklist configured by your school: ${state.mandatoryDocumentTypes.join(', ')}. Verification and final approval remain with the School Administrator.',
          style: TextStyle(
            fontSize: 10,
            color: AppPalette.of(context).muted,
            height: 1.8,
          ),
        ),
        ...state.vehicles
            .where((v) => vehicleId == null || v.id == vehicleId)
            .map(
              (v) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeading('${v.name} · ${v.registration}'),
                  ...state.documents
                      .where((d) => d.vehicleId == v.id)
                      .map((d) => DocumentTile(state: state, document: d)),
                ],
              ),
            ),
      ],
    ),
  );
}

class DocumentTile extends StatelessWidget {
  const DocumentTile({super.key, required this.state, required this.document});
  final AppState state;
  final VehicleDocument document;
  @override
  Widget build(BuildContext context) {
    final d = document;
    final days = d.expiry.difference(state.today).inDays;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        onTap: () async => openPage(
          context,
          DocumentDetailScreen(state: state, documentId: d.id),
        ),
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Icon(
              Icons.description_outlined,
              color: d.status == 'Expired'
                  ? AppPalette.of(context).danger
                  : AppPalette.of(context).warning,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.name,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${d.status == 'Expired' ? 'Expired' : 'Expires'} ${shortDate(d.expiry)}${days >= 0 && days < 31 ? ' · due soon' : ''}',
                    style: TextStyle(
                      fontSize: 9,
                      color: days < 31
                          ? AppPalette.of(context).warning
                          : AppPalette.of(context).muted,
                    ),
                  ),
                ],
              ),
            ),
            StatusChip(d.status),
          ],
        ),
      ),
    );
  }
}

class DocumentDetailScreen extends StatelessWidget {
  const DocumentDetailScreen({
    super.key,
    required this.state,
    required this.documentId,
  });
  final AppState state;
  final String documentId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final d = state.documents.firstWhere((d) => d.id == documentId);
      return AppPage(
        title: d.name,
        subtitle: '${state.vehicle(d.vehicleId).name} · ${d.number}',
        children: [
          StatusChip(d.status),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: .8,
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: state.serverMode
                    ? ServerDocument(state: state, document: d)
                    : Image.asset(d.asset, fit: BoxFit.contain),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              'Pinch to inspect · Fictional sample certificate',
              style: TextStyle(
                fontSize: 9,
                color: AppPalette.of(context).muted,
              ),
            ),
          ),
          const SizedBox(height: 20),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Document no. ${d.number}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Valid until ${shortDate(d.expiry)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppPalette.of(context).muted,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Verification: ${d.status}',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: d.status == 'Under Review'
                ? null
                : () => _renew(context, d),
            icon: const Icon(Icons.upload_file_outlined, size: 18),
            label: Text(
              d.status == 'Under Review'
                  ? 'Awaiting school review'
                  : 'Submit sample renewal',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Submitting a renewal does not verify the document or restore vehicle approval. The School Administrator reviews the submission.',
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
  Future<void> _renew(BuildContext context, VehicleDocument d) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit a renewal?'),
        content: Text(
          state.serverMode
              ? 'Create a renewal record. The attached certificate must be independently reviewed by your school before the vehicle can be approved.'
              : 'Attach the bundled fictional sample certificate as a demo renewal, valid for one year. Its status will become Under Review.\n\nNo files are uploaded to a service.',
        ),
        actions: [
          TextButton(
            onPressed: () async => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async => Navigator.pop(context, true),
            child: const Text('Attach sample'),
          ),
        ],
      ),
    );
    if (result == true) {
      await state.renewDocument(d.id);
      if (!context.mounted) return;
      if (context.mounted) {
        showFeedback(
          context,
          state.serverMode && state.serverError != null
              ? state.serverError!
              : 'Renewal submitted for school review.',
        );
      }
    }
  }
}
