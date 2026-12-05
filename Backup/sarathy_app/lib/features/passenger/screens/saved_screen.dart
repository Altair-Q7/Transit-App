import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/common.dart';
import '../widgets/network_notice.dart';
import '../widgets/transit_tiles.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final saved = app.stops
        .where((s) => app.savedStops.contains(s.id))
        .toList();
    return RefreshIndicator(
      onRefresh: app.refreshHome,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
        children: [
          Text(
            'Your everyday\nstarts here.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          Text(
            'Keep your regular stops one tap away.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 22),
          const NetworkNotice(),
          if (saved.isEmpty)
            const EmptyState(
              'Tap the bookmark on any stop to save it here. Your favourites stay on this device.',
              title: 'A place for your favourites',
              icon: Icons.bookmark_add_outlined,
            ),
          ...saved.map(StopTile.new),
        ],
      ),
    );
  }
}
