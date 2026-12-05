import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../../../shared/widgets/common.dart';
import 'explore_screen.dart';
import 'journey_screen.dart';
import 'saved_screen.dart';
import 'more_screen.dart';
import 'alerts_screen.dart';

/// A small shell keeps each passenger task in its own screen file.
class PassengerShell extends StatefulWidget {
  const PassengerShell({super.key});
  @override
  State<PassengerShell> createState() => _PassengerShellState();
}

class _PassengerShellState extends State<PassengerShell> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: const SarathyBrand(compact: true),
        actions: [
          if (app.demoMode)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: StatusPill(
                'DEMO',
                small: true,
                icon: Icons.science_outlined,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filledTonal(
              tooltip: 'Service alerts',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AlertsScreen()),
              ),
              icon: Badge(
                isLabelVisible: app.alerts.isNotEmpty,
                label: Text('${app.alerts.length}'),
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          ),
        ],
      ),
      body: PageBody(
        child: IndexedStack(
          index: _tab,
          children: [
            ExploreScreen(onPlan: () => setState(() => _tab = 1)),
            JourneyScreen(isActive: _tab == 1),
            const SavedScreen(),
            const MoreScreen(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.alt_route_rounded),
            label: 'Plan trip',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_outline_rounded),
            selectedIcon: Icon(Icons.bookmark_rounded),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            label: 'More',
          ),
        ],
      ),
    );
  }
}
