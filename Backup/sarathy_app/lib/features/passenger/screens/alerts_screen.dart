import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../widgets/network_notice.dart';
import 'tracking_screen.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Service updates')),
      body: PageBody(
        child: RefreshIndicator(
          onRefresh: app.refreshHome,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'A clearer road ahead.',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Verified updates from the people running your buses.',
              ),
              const SizedBox(height: 24),
              const NetworkNotice(),
              if (app.alerts.isEmpty)
                const EmptyState(
                  'There are no verified service disruptions to show.',
                  title: 'You’re all caught up',
                  icon: Icons.check_circle_outline_rounded,
                ),
              ...app.alerts.map(
                (alert) => Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TrackingScreen(tripId: alert.tripId),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                StatusPill(
                                  humanize(alert.type).toUpperCase(),
                                  color: const Color(0xffae5a29),
                                  icon: Icons.warning_amber_rounded,
                                  small: true,
                                ),
                                const StatusPill(
                                  'VERIFIED',
                                  color: SarathyColors.teal,
                                  icon: Icons.verified_outlined,
                                  small: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 15),
                            Text(
                              alert.busRegistration,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(alert.routeName),
                            if (alert.note.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(alert.note),
                              ),
                            const SizedBox(height: 15),
                            Text(
                              'Status: ${humanize(alert.workStatus)}',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
