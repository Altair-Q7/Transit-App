import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SectionTitle('Appearance'),
            DropdownButtonFormField<String>(
              initialValue: app.themeName,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Theme'),
              items: const [
                DropdownMenuItem(value: 'system', child: Text('Follow device')),
                DropdownMenuItem(value: 'light', child: Text('Light')),
                DropdownMenuItem(value: 'dark', child: Text('Dark')),
              ],
              onChanged: (value) {
                if (value != null) app.setTheme(value);
              },
            ),
            const SectionTitle('Location and privacy'),
            const Text(
              'Passengers can search manually or choose to find nearby stops. Crew location is shared only while a trip is active and sharing is enabled. Pending crew locations are stored on this device until uploaded or the trip is ended.',
            ),
            const SectionTitle('About arrivals'),
            const Text(
              'Arrival times are approximate estimates from recent GPS and route distance. Stale or unavailable positions are shown clearly. Sample routes are for learning and are not a published bus timetable.',
            ),
            const SectionTitle('About Sarathy'),
            const Text(
              'Your journey, guided.\nPassenger information · Crew tracking · Operator workspace',
            ),
            const SizedBox(height: 20),
            Card(
              child: ListTile(
                leading: const Icon(Icons.code_rounded),
                title: const Text('Open-source licenses'),
                subtitle: const Text('The libraries that help power Sarathy'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Sarathy',
                  applicationLegalese:
                      'Maps © OpenStreetMap contributors\nMap rendering: MapLibre · Default tiles: OpenFreeMap',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
