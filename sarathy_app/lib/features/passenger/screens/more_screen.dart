import 'package:flutter/material.dart';
import '../../../core/config.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../../auth/screens/login_screen.dart';
import '../../crew/screens/crew_screen.dart';
import '../../operator/screens/operator_screen.dart';
import '../../settings/screens/settings_screen.dart';
import 'alerts_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  void _login(BuildContext context, String role, [String? identifier]) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              LoginScreen(role: role, initialIdentifier: identifier),
        ),
      );
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
      children: [
        Text(
          'Make it your\nSarathy.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 10),
        Text(
          'A passenger, a crew, a whole city connected.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        _link(
          context,
          Icons.notifications_none_rounded,
          'Service updates',
          'Verified information for a smoother journey',
          () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const AlertsScreen())),
        ),
        _link(
          context,
          Icons.settings_outlined,
          'Settings',
          'Appearance, privacy & arrival information',
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          ),
        ),
        const SectionTitle('For the people behind the journey'),
        if (app.role != null)
          _link(
            context,
            Icons.work_outline_rounded,
            'Open ${app.role} workspace',
            app.role == 'crew'
                ? 'Your trip, location sharing & reports'
                : 'Your fleet, routes & incident work',
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => app.role == 'crew'
                    ? const CrewScreen()
                    : const OperatorScreen(),
              ),
            ),
          )
        else ...[
          _link(
            context,
            Icons.directions_bus_outlined,
            'Crew sign in',
            'Start a trip and keep passengers informed',
            () => _login(context, 'crew'),
          ),
          _link(
            context,
            Icons.dashboard_outlined,
            'Operator sign in',
            'Manage the fleet and review service reports',
            () => _login(context, 'operator'),
          ),
        ],
        if (app.demoMode && app.role == null) ...[
          const SectionTitle(
            'Try the demo',
            subtitle: 'One operator. Two crews. Real workflows.',
          ),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xffffeee3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'These accounts use a sample fleet for testing. Select an account, then enter the demo password supplied with this build.',
              style: TextStyle(
                color: Color(0xff80512f),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _demo(
            context,
            'Fleet operator',
            AppConfig.demoOperatorEmail,
            Icons.dashboard_outlined,
            'operator',
          ),
          for (var i = 0; i < AppConfig.demoCrewPhones.length; i++)
            _demo(
              context,
              'Crew ${i + 1}',
              AppConfig.demoCrewPhones[i],
              Icons.directions_bus_outlined,
              'crew',
            ),
        ],
        const SizedBox(height: 30),
        const Center(
          child: Text(
            'YOUR JOURNEY, GUIDED.',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 2.1,
              color: SarathyColors.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Built with open-source tools. Maps © OpenStreetMap contributors.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: SarathyColors.muted),
        ),
      ],
    );
  }

  Widget _link(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback tap,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 11,
        ),
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(subtitle, style: const TextStyle(fontSize: 12)),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: tap,
      ),
    ),
  );
  Widget _demo(
    BuildContext context,
    String label,
    String id,
    IconData icon,
    String role,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(label, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text(id, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.login_rounded, size: 20),
        onTap: () => _login(context, role, id),
      ),
    ),
  );
}
