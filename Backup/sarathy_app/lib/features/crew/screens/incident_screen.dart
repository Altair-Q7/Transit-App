import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';
import '../../auth/widgets/session_expired.dart';

class IncidentScreen extends StatefulWidget {
  const IncidentScreen({super.key});
  @override
  State<IncidentScreen> createState() => _IncidentScreenState();
}

class _IncidentScreenState extends State<IncidentScreen> {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController();
  String _type = 'traffic';
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.role != 'crew') return const SessionExpiredScreen(role: 'crew');
    return Scaffold(
      appBar: AppBar(title: const Text('Report an incident')),
      body: PageBody(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const StatusPill(
              'KEEP EVERYONE INFORMED',
              icon: Icons.campaign_outlined,
              small: true,
            ),
            const SizedBox(height: 18),
            Text(
              'What’s happening\non the road?',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            const Text(
              'Your operator reviews the report before an alert is shared with passengers.',
              style: TextStyle(color: SarathyColors.muted, height: 1.5),
            ),
            const SizedBox(height: 26),
            Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(
                      labelText: 'Incident type',
                      prefixIcon: Icon(Icons.warning_amber_rounded),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'traffic',
                        child: Text('Traffic delay'),
                      ),
                      DropdownMenuItem(
                        value: 'breakdown',
                        child: Text('Bus breakdown'),
                      ),
                      DropdownMenuItem(
                        value: 'emergency',
                        child: Text('Emergency'),
                      ),
                    ],
                    onChanged: (value) => setState(() => _type = value!),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _note,
                    maxLines: 5,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'What happened?',
                      alignLabelWithHint: true,
                      hintText:
                          'Add the location and what passengers should know.',
                    ),
                    validator: (value) => (value?.trim().length ?? 0) < 3
                        ? 'Add a short description'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  ActionButton(
                    label: 'Send report',
                    icon: Icons.send_rounded,
                    action: () async {
                      if (!_form.currentState!.validate()) return;
                      await app.reportIncident(_type, _note.text);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Your operator received the report.'),
                          ),
                        );
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }
}
