part of 'manager_screens.dart';

class RoutesScreen extends StatelessWidget {
  const RoutesScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Routes & stops',
    subtitle: 'The school’s route reference for this demonstration.',
    children: [
      ...state.routes.map(
        (r) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.yellow.withValues(alpha: .2),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        r.code,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${r.distance} · ${r.stops.length} stops',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppPalette.of(context).muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(),
                ...r.stops.map(
                  (s) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: AppPalette.of(context).warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.name,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        Text(
                          s.time,
                          style: TextStyle(
                            fontSize: 9,
                            color: AppPalette.of(context).muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      Text(
        'This reference keeps the shared demo routes consistent. Detailed route-editing workflows are marked Proposed in the product specification.',
        style: TextStyle(
          fontSize: 10,
          color: AppPalette.of(context).muted,
          height: 1.8,
        ),
      ),
    ],
  );
}
