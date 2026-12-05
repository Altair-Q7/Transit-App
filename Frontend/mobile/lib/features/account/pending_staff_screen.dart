import 'package:flutter/material.dart';
import '../../data/app_state.dart';
import '../../shared/common_screens.dart';
import '../../shared/ui.dart';
import 'staff_documents_screen.dart';

/// Personal account access stays available while independent school review is
/// pending. Operational navigation is intentionally outside this screen.
class PendingStaffScreen extends StatelessWidget {
  const PendingStaffScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final person = state.staff
        .where((s) => s.id == state.accountId)
        .firstOrNull;
    if (person == null) return const SizedBox();
    return AppPage(
      title: 'Profile & Documents',
      children: [
        const Brand(),
        const SizedBox(height: 24),
        Text(
          'Welcome, ${person.name}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: StatusChip(person.status),
        ),
        const SizedBox(height: 18),
        const SurfaceCard(
          child: Text(
            'Your personal account is available. Operational access requires independent school verification; submitting records does not approve them.',
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () =>
              openPage(context, StaffDocumentsScreen(state: state)),
          icon: const Icon(Icons.badge_outlined),
          label: const Text('My profile & documents'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => openPage(context, ProfileScreen(state: state)),
          child: const Text('Account & preferences'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: state.signOut,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign out'),
        ),
        const SizedBox(height: 24),
        const DemoPill(),
      ],
    );
  }
}
