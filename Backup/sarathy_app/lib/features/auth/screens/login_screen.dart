import 'package:flutter/material.dart';
import '../../../core/config.dart';
import '../../../shared/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../../../shared/widgets/common.dart';
import '../../crew/screens/crew_screen.dart';
import '../../operator/screens/operator_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.role, this.initialIdentifier});
  final String role;
  final String? initialIdentifier;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _identifier, _password;
  bool _busy = false, _hidden = true;
  String? _error;
  bool get _crew => widget.role == 'crew';
  @override
  void initState() {
    super.initState();
    _identifier = TextEditingController(text: widget.initialIdentifier);
    // Only explicit testing builds can provide a demo password. Normal builds
    // never carry staff credentials, and passengers never need an account.
    _password = TextEditingController(
      text: widget.initialIdentifier != null ? AppConfig.demoPassword : '',
    );
  }

  Future<void> _login() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.of(
        context,
      ).login(widget.role, _identifier.text, _password.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => _crew ? const CrewScreen() : const OperatorScreen(),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_crew ? 'Crew sign in' : 'Operator sign in')),
    body: PageBody(
      maxWidth: 520,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              color: SarathyColors.navy,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SarathyBrand(
                  light: true,
                  compact: true,
                  module: _crew ? 'Crew command' : 'Operator workspace',
                ),
                const SizedBox(height: 30),
                Text(
                  _crew
                      ? 'Every journey\nstarts with you.'
                      : 'A clearer view\nof your fleet.',
                  style: const TextStyle(
                    fontSize: 29,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.6,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _crew
                      ? 'Start a trip. Share the road ahead.'
                      : 'Keep your people, buses and passengers connected.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xffc1d4dc),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          if (widget.initialIdentifier != null)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: StatusPill(
                'DEMO ACCOUNT SELECTED',
                icon: Icons.science_outlined,
                small: true,
              ),
            ),
          Form(
            key: _form,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _identifier,
                    decoration: InputDecoration(
                      labelText: _crew ? 'Phone number' : 'Email',
                      prefixIcon: Icon(
                        _crew
                            ? Icons.phone_outlined
                            : Icons.mail_outline_rounded,
                      ),
                    ),
                    keyboardType: _crew
                        ? TextInputType.phone
                        : TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter your account details'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: _hidden,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        tooltip: _hidden ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => _hidden = !_hidden),
                        icon: Icon(
                          _hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    onFieldSubmitted: (_) => _login(),
                    validator: (value) => value == null || value.isEmpty
                        ? 'Enter your password'
                        : null,
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: ErrorNotice(_error!),
                    ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _busy ? null : _login,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_forward_rounded, size: 19),
                    label: Text(_busy ? 'Signing in…' : 'Sign in'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            _crew
                ? 'Use the account your operator provided. Location is shared only during an active trip while sharing is enabled.'
                : 'Operator accounts manage fleet access and verify service reports.',
            style: TextStyle(
              fontSize: 12,
              height: 1.55,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (AppScope.of(context).demoMode)
            const Padding(
              padding: EdgeInsets.only(top: 15),
              child: Text(
                'The free testing server may take a moment to wake up.',
                style: TextStyle(fontSize: 11, color: SarathyColors.muted),
              ),
            ),
        ],
      ),
    ),
  );
  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }
}
