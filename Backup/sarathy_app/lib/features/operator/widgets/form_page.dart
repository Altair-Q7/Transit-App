import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/common.dart';
import '../../auth/widgets/session_expired.dart';

/// Every field stays mounted so validation also covers stops below the fold.
class FleetFormPage extends StatefulWidget {
  const FleetFormPage({
    super.key,
    required this.title,
    required this.formKey,
    required this.children,
    required this.onSave,
    this.saveLabel = 'Save changes',
  });
  final String title, saveLabel;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;
  final Future<void> Function() onSave;

  @override
  State<FleetFormPage> createState() => _FleetFormPageState();
}

class _FleetFormPageState extends State<FleetFormPage> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.role != 'operator') {
      return const SessionExpiredScreen(role: 'operator');
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: PageBody(
        maxWidth: 720,
        child: Form(
          key: widget.formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeFocus(
                  excluding: _saving,
                  child: AbsorbPointer(
                    absorbing: _saving,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.children,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                ActionButton(
                  label: widget.saveLabel,
                  icon: Icons.check_rounded,
                  action: () async {
                    if (_saving || !widget.formKey.currentState!.validate()) {
                      return;
                    }
                    final token = app.api.token;
                    if (token == null || app.role != 'operator') {
                      throw StateError('Sign in again before saving.');
                    }
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() => _saving = true);
                    try {
                      await widget.onSave();
                      // Logout or a new login may happen while HTTP is pending.
                      if (context.mounted &&
                          app.role == 'operator' &&
                          app.api.token == token) {
                        Navigator.of(context).pop();
                      }
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String? requiredText(String? value) =>
    value == null || value.trim().isEmpty ? 'This field is required' : null;
