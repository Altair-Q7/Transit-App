import 'package:flutter/material.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/widgets/common.dart';
import '../screens/login_screen.dart';

class SessionExpiredScreen extends StatelessWidget {
  const SessionExpiredScreen({super.key, required this.role});
  final String role;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Your workspace')),
    body: PageBody(
      maxWidth: 540,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 40),
          EmptyState(
            AppScope.of(context).sessionMessage ??
                'Sign in to open your staff workspace.',
            title: 'Let’s get you back in',
            icon: Icons.lock_outline_rounded,
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(builder: (_) => LoginScreen(role: role)),
            ),
            child: const Text('Sign in again'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
            child: const Text('Back to passenger app'),
          ),
        ],
      ),
    ),
  );
}
