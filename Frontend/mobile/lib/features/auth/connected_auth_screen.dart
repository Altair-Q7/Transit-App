import 'package:flutter/material.dart';
import '../../data/app_state.dart';
import '../../shared/ui.dart';

/// Connected authentication never validates against local preview accounts.
class ConnectedAuthScreen extends StatefulWidget {
  const ConnectedAuthScreen({super.key, required this.state});
  final AppState state;
  @override
  State<ConnectedAuthScreen> createState() => _ConnectedAuthScreenState();
}

class _ConnectedAuthScreenState extends State<ConnectedAuthScreen> {
  final contact = TextEditingController(text: 'fleet@stcarlos.demo');
  final password = TextEditingController(text: 'Sarathy@123');
  final code = TextEditingController();
  String? challenge, error, demoCode;
  bool busy = false, obscure = true;
  @override
  void dispose() {
    contact.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (challenge != null) {
        await widget.state.verifyServer(challenge!, code.text.trim());
        if (!context.mounted) return;
      } else {
        final response = await widget.state.loginServer(
          contact.text,
          password.text,
        );
        if (!context.mounted) return;
        if (response['mfaRequired'] == true && mounted) {
          setState(() {
            challenge = response['challengeId'] as String;
            demoCode = response['demoCode']?.toString();
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> recovery({bool invitation = false}) async {
    final reference = TextEditingController();
    final otp = TextEditingController();
    final newPassword = TextEditingController();
    final target = TextEditingController(text: contact.text);
    String? dialogError, notice;
    bool requested = false, saving = false;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(
            invitation ? 'Activate school invitation' : 'Recover your account',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: target,
                  decoration: const InputDecoration(
                    labelText: 'Invited or registered contact',
                  ),
                ),
                if (invitation)
                  TextField(
                    controller: reference,
                    decoration: const InputDecoration(
                      labelText: 'School invitation code',
                    ),
                  ),
                if (requested) ...[
                  TextField(
                    controller: otp,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Verification code',
                    ),
                  ),
                  TextField(
                    controller: newPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'New password',
                    ),
                  ),
                ],
                if (notice != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(notice!),
                  ),
                if (dialogError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      dialogError!,
                      style: TextStyle(color: AppPalette.of(context).danger),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      update(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        if (!requested) {
                          final result = await widget.state.api!.request(
                            'POST',
                            invitation
                                ? '/auth/invitations/verify'
                                : '/auth/recovery/request',
                            {
                              'contact': target.text.trim(),
                              if (invitation) 'code': reference.text.trim(),
                            },
                          );
                          update(() {
                            requested = true;
                            notice = result['demoCode'] != null
                                ? 'Demo verification code: ${result['demoCode']}'
                                : 'If the contact matches, use the verification code delivered to it.';
                          });
                        } else {
                          await widget.state.api!.request(
                            'POST',
                            invitation
                                ? '/auth/invitations/accept'
                                : '/auth/recovery/confirm',
                            {
                              'contact': target.text.trim(),
                              if (invitation) 'code': reference.text.trim(),
                              if (invitation) 'otp': otp.text.trim(),
                              if (!invitation) 'code': otp.text.trim(),
                              'password': newPassword.text,
                            },
                          );
                          if (context.mounted) Navigator.pop(context);
                          if (mounted) {
                            showFeedback(
                              this.context,
                              invitation
                                  ? 'Contact activated. Sign in to complete your school approval workflow.'
                                  : 'Password updated. Sign in with your new password.',
                            );
                          }
                        }
                      } catch (e) {
                        update(() => dialogError = e.toString());
                      } finally {
                        if (context.mounted) update(() => saving = false);
                      }
                    },
              child: Text(
                saving
                    ? 'Please wait…'
                    : requested
                    ? 'Confirm'
                    : 'Request code',
              ),
            ),
          ],
        ),
      ),
    );
    reference.dispose();
    otp.dispose();
    newPassword.dispose();
    target.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: widget.state.darkMode
                ? 'Switch to light mode'
                : 'Switch to dark mode',
            onPressed: () => widget.state.setDarkMode(!widget.state.darkMode),
            icon: Icon(
              widget.state.darkMode
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Brand(),
                  const SizedBox(height: 36),
                  Text(
                    challenge == null
                        ? 'Your school.\nConnected.'
                        : 'One more step.',
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w700,
                      color: p.text,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    challenge == null
                        ? 'Sign in to your school workspace. Changes are securely saved to Sarathy.'
                        : 'Enter the verification code for this sign-in.',
                    style: TextStyle(color: p.muted),
                  ),
                  const SizedBox(height: 28),
                  if (challenge == null) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final a in [
                          ('School admin', 'admin'),
                          ('Fleet manager', 'fleet'),
                          ('Driver', 'ramesh'),
                          ('Attendant', 'anitha'),
                          ('Parent', 'james'),
                        ])
                          ActionChip(
                            label: Text(a.$1),
                            onPressed: busy
                                ? null
                                : () => setState(
                                    () =>
                                        contact.text = '${a.$2}@stcarlos.demo',
                                  ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: contact,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email or phone',
                        prefixIcon: Icon(Icons.alternate_email),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: password,
                      obscureText: obscure,
                      onSubmitted: (_) => busy ? null : submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => obscure = !obscure),
                          icon: Icon(
                            obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                  ] else
                    TextField(
                      controller: code,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: 'Verification code',
                      ),
                      onSubmitted: (_) => busy ? null : submit(),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(error!, style: TextStyle(color: p.danger)),
                    ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: busy || widget.state.restoringSession
                          ? null
                          : submit,
                      child: Text(
                        busy
                            ? 'Connecting…'
                            : widget.state.restoringSession
                            ? 'Restoring session…'
                            : challenge == null
                            ? 'Sign in'
                            : 'Verify and continue',
                        style: TextStyle(
                          color: busy || widget.state.restoringSession
                              ? p.muted
                              : p.onAccent,
                        ),
                      ),
                    ),
                  ),
                  if (challenge != null)
                    TextButton(
                      onPressed: () => setState(() {
                        challenge = null;
                        code.clear();
                      }),
                      child: const Text('Back to sign in'),
                    ),
                  if (challenge == null) ...[
                    TextButton(
                      onPressed: () => recovery(),
                      child: const Text('Forgot password?'),
                    ),
                    OutlinedButton(
                      onPressed: () => recovery(invitation: true),
                      child: const Text('Activate school invitation'),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.warningSurface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      'ST. CARLOS · PERMANENT DEMO SCHOOL\nFictional school data is stored in the server database.\nPassword: Sarathy@123${demoCode == null ? '' : ' · Verification: $demoCode'}',
                      style: TextStyle(color: p.warning, fontSize: 12),
                    ),
                  ),
                  if (widget.state.serverError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        widget.state.serverError!,
                        style: TextStyle(color: p.danger),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
