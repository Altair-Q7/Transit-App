import 'package:flutter/material.dart';
import 'connected_auth_screen.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../shared/ui.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.state});
  final AppState state;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  String _view = 'welcome', _account = 'manager-1', _error = '';
  UserRole _role = UserRole.fleetManager;
  final _email = TextEditingController(text: 'fleet@stcarlos.demo'),
      _password = TextEditingController(text: 'Sarathy@123'),
      _otp = TextEditingController(),
      _confirm = TextEditingController(),
      _invite = TextEditingController();
  bool _obscure = true, _recover = false, _inviting = false;
  int _failures = 0;
  DateTime? _lockedUntil;
  List<(String, String, String)> get _accounts => switch (_role) {
    UserRole.schoolAdmin =>
      widget.state.schoolAdministrators
          .map((a) => (a.id, a.name, a.email))
          .toList(),
    UserRole.fleetManager => [
      ('manager-1', 'Arun Thomas', 'fleet@stcarlos.demo'),
      ...widget.state.staff
          .where((m) => m.role == UserRole.fleetManager && m.id != 'manager-1')
          .map((m) => (m.id, m.name, widget.state.staffEmails[m.id] ?? '')),
    ],
    UserRole.driver || UserRole.attendant =>
      widget.state.staff
          .where((m) => m.role == _role)
          .map((m) => (m.id, m.name, widget.state.staffEmails[m.id] ?? ''))
          .toList(),
    UserRole.parent =>
      widget.state.guardians.map((g) => (g.id, g.name, g.email)).toList(),
  };
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _otp.dispose();
    _confirm.dispose();
    _invite.dispose();
    super.dispose();
  }

  void _change(String view) {
    setState(() {
      _view = view;
      _error = '';
    });
  }

  void _login() {
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      setState(
        () => _error =
            'Too many attempts. Please wait 30 seconds before trying again.',
      );
      return;
    }
    final match = _accounts
        .where((a) => widget.state.matchesAccountContact(a.$1, _email.text))
        .firstOrNull;
    if (match == null || _password.text != widget.state.passwordFor(match.$1)) {
      _failures++;
      if (_failures >= 3) {
        _lockedUntil = DateTime.now().add(Duration(seconds: 30));
      }
      setState(
        () => _error =
            'Check your account details and try again.${_failures >= 3 ? ' Temporarily locked for 30 seconds.' : ''}',
      );
      return;
    }
    if (_role == UserRole.schoolAdmin &&
        !widget.state.schoolAdministrators
            .firstWhere((a) => a.id == match.$1)
            .active) {
      setState(
        () => _error =
            'This school administrator account is pending activation or deactivated.',
      );
      return;
    }
    if (_role == UserRole.parent &&
        !widget.state.guardians.any(
          (g) => g.id == match.$1 && g.approvedChildIds.isNotEmpty,
        )) {
      _change('pending');
      return;
    }
    if ([
          UserRole.fleetManager,
          UserRole.driver,
          UserRole.attendant,
        ].contains(_role) &&
        !widget.state.member(match.$1).contactVerified) {
      _account = match.$1;
      _inviting = false;
      _change('pending');
      return;
    }
    _account = match.$1;
    _recover = false;
    _inviting = false;
    if (_role == UserRole.fleetManager || _role == UserRole.schoolAdmin) {
      _otp.clear();
      _change('otp');
    } else {
      widget.state.signIn(_role, accountId: _account);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.state.serverMode) {
      return ConnectedAuthScreen(state: widget.state);
    }
    if (_view == 'welcome') return _welcome(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => _change(_view == 'login' ? 'welcome' : 'login'),
          icon: Icon(Icons.arrow_back_rounded),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 20),
            child: Center(child: DemoPill()),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 12, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Brand(), SizedBox(height: 38), ..._content(context)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) => switch (_view) {
    'login' => [
      _eyebrow('YOUR SCHOOL. CONNECTED.'),
      _title('Welcome back.'),
      _description('A safer school day starts with a connected journey.'),
      SizedBox(height: 24),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: UserRole.values
            .map(
              (r) => ChoiceChip(
                label: Text(
                  r == UserRole.parent ? 'Parent / Guardian' : r.label,
                  style: TextStyle(fontSize: 11),
                ),
                selected: _role == r,
                onSelected: (_) => setState(() {
                  _role = r;
                  _account = _accounts.first.$1;
                  _email.text = _accounts.first.$3;
                  _error = '';
                }),
                selectedColor: AppColors.yellow,
                showCheckmark: false,
              ),
            )
            .toList(),
      ),
      SizedBox(height: 20),
      DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: _account,
        key: ValueKey(_role),
        decoration: InputDecoration(
          labelText: 'Demo account',
          prefixIcon: Icon(Icons.person_outline_rounded),
        ),
        items: _accounts
            .map((a) => DropdownMenuItem(value: a.$1, child: Text(a.$2)))
            .toList(),
        onChanged: (v) => setState(() {
          _account = v!;
          _email.text = _accounts.firstWhere((a) => a.$1 == v).$3;
        }),
      ),
      SizedBox(height: 16),
      TextField(
        controller: _email,
        decoration: InputDecoration(
          labelText: 'Email or phone number',
          prefixIcon: Icon(Icons.alternate_email_rounded),
        ),
        keyboardType: TextInputType.emailAddress,
      ),
      SizedBox(height: 16),
      TextField(
        controller: _password,
        obscureText: _obscure,
        decoration: InputDecoration(
          labelText: 'Password',
          prefixIcon: Icon(Icons.lock_outline_rounded),
          suffixIcon: IconButton(
            onPressed: () => setState(() => _obscure = !_obscure),
            icon: Icon(
              _obscure
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ),
        onSubmitted: (_) => _login(),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () {
            _recover = true;
            _change('recover');
          },
          child: Text('Forgot password?'),
        ),
      ),
      _errorText(),
      _button('Sign in', _login, Icons.arrow_forward_rounded),
      SizedBox(height: 16),
      Center(
        child: Text(
          'Have an invitation from your school?',
          style: TextStyle(color: AppPalette.of(context).muted, fontSize: 11),
        ),
      ),
      SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: () {
            _inviting = true;
            _change('invite');
          },
          child: Text('Activate invited account'),
        ),
      ),
      SizedBox(height: 22),
      _demoNote(
        'Password: Sarathy@123   ·   OTP: 246810\nLocal demonstration only. No messages are sent.',
      ),
    ],
    'recover' => [
      _eyebrow('ACCOUNT RECOVERY'),
      _title('Let’s get you back in.'),
      _description(
        'Enter your registered contact. If an account matches, a recovery code will be available.',
      ),
      SizedBox(height: 26),
      TextField(
        controller: _email,
        decoration: InputDecoration(
          labelText: 'Email or phone number',
          prefixIcon: Icon(Icons.person_outline),
        ),
      ),
      SizedBox(height: 22),
      _button('Request recovery code', () {
        if (_email.text.trim().isEmpty) {
          setState(() => _error = 'Enter an email address or phone number.');
          return;
        }
        _recover = true;
        _inviting = false;
        _otp.clear();
        _change('otp');
      }),
      _errorText(),
      SizedBox(height: 22),
      _demoNote(
        'For privacy, this flow gives the same response for every contact. Demo recovery code: 246810.',
      ),
    ],
    'otp' => [
      _eyebrow(_recover ? 'PASSWORD RECOVERY' : 'ONE MORE STEP'),
      _title('Verify your account.'),
      _description(
        _recover
            ? 'If your account exists, enter its six-digit recovery code.'
            : _inviting
            ? 'Verify control of the school-invited contact.'
            : 'Administrator and Fleet Manager access require password and OTP verification.',
      ),
      SizedBox(height: 30),
      TextField(
        controller: _otp,
        keyboardType: TextInputType.number,
        maxLength: 6,
        style: TextStyle(
          fontSize: 27,
          letterSpacing: 12,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          labelText: '6-digit verification code',
          counterText: '',
        ),
      ),
      SizedBox(height: 12),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => showFeedback(
            context,
            'Demo code reissued: 246810. No SMS or email was sent.',
          ),
          child: Text('Resend demo code'),
        ),
      ),
      _errorText(),
      _button('Verify and continue', () {
        if (_otp.text != '246810') {
          setState(() => _error = 'Enter the demo code 246810.');
          return;
        }
        if (_recover || _inviting) {
          _password.clear();
          _confirm.clear();
          _change('reset');
        } else {
          widget.state.signIn(_role, accountId: _account);
        }
      }),
      SizedBox(height: 24),
      _demoNote('This is a local OTP simulation. Use 246810.'),
    ],
    'reset' => [
      _eyebrow(_inviting ? 'INVITATION ACTIVATION' : 'PASSWORD RECOVERY'),
      _title(_inviting ? 'Create your password.' : 'A fresh start.'),
      _description(
        'Use at least 8 characters, a number and a special character.',
      ),
      SizedBox(height: 26),
      TextField(
        controller: _password,
        obscureText: true,
        decoration: InputDecoration(
          labelText: 'New password',
          prefixIcon: Icon(Icons.lock_outline),
        ),
      ),
      SizedBox(height: 16),
      TextField(
        controller: _confirm,
        obscureText: true,
        decoration: InputDecoration(
          labelText: 'Confirm password',
          prefixIcon: Icon(Icons.lock_outline),
        ),
      ),
      SizedBox(height: 22),
      _errorText(),
      _button(_inviting ? 'Activate invited account' : 'Reset demo password', () {
        final p = _password.text;
        if (p.length < 8 ||
            !RegExp(r'[0-9]').hasMatch(p) ||
            !RegExp(r'[^a-zA-Z0-9]').hasMatch(p)) {
          setState(
            () => _error =
                'Include at least 8 characters, a number and a special character.',
          );
          return;
        }
        if (_confirm.text != p) {
          setState(() => _error = 'Your passwords must match.');
          return;
        }
        if (_inviting) {
          final error = widget.state.acceptInvitation(
            code: _invite.text,
            contact: _email.text,
            otp: _otp.text,
            password: p,
          );
          if (error != null) {
            setState(() => _error = error);
            return;
          }
        } else {
          final found = _accounts
              .where(
                (a) => widget.state.matchesAccountContact(a.$1, _email.text),
              )
              .firstOrNull;
          if (found != null) widget.state.recoverPassword(found.$1, p);
        }
        _change(_inviting ? 'pending' : 'recovered');
      }),
      SizedBox(height: 20),
      _demoNote(
        'Offline demo passwords are saved on this device. Reset the demo workspace to restore the original accounts.',
      ),
    ],
    'invite' => [
      _eyebrow('SCHOOL CONTROLLED ACCESS'),
      _title('Your journey begins\nwith an invitation.'),
      _description(
        'Accounts are created by your school. Use your invitation to verify your contact and submit your details for approval.',
      ),
      SizedBox(height: 24),
      TextField(
        controller: _invite,
        decoration: InputDecoration(
          labelText: 'School invitation code',
          hintText: 'Code shown in the school invitation',
          prefixIcon: Icon(Icons.mail_outline_rounded),
        ),
      ),
      SizedBox(height: 16),
      TextField(
        controller: _email,
        decoration: InputDecoration(
          labelText: 'Invited email or phone',
          prefixIcon: Icon(Icons.alternate_email),
        ),
      ),
      SizedBox(height: 22),
      _errorText(),
      _button('Verify invitation', () {
        final invitation = widget.state.matchingInvitation(
          _invite.text,
          _email.text,
        );
        if (invitation == null) {
          setState(
            () => _error =
                'Use the unused invitation code and matching contact created by your school.',
          );
          return;
        }
        _account = invitation.accountId;
        _role = widget.state.accountRole(_account)!;
        _recover = false;
        _inviting = true;
        _otp.clear();
        _change('otp');
      }),
      SizedBox(height: 22),
      _demoNote(
        'A School Administrator creates the account and its local invitation code in this running demo. Contact verification does not approve staff eligibility or a parent–child relationship.',
      ),
    ],
    'pending' => [
      _stateIcon(Icons.hourglass_top_rounded),
      _title('Your school takes it\nfrom here.'),
      _description(
        'Contact activation, staff document review and guardian relationship approval are separate steps. An authorised school administrator grants operational access after the required checks.',
      ),
      SizedBox(height: 30),
      if ([
            UserRole.driver,
            UserRole.attendant,
            UserRole.fleetManager,
          ].contains(_role) &&
          widget.state.staff.any(
            (s) => s.id == _account && s.contactVerified,
          )) ...[
        _button(
          'Open my profile & documents',
          () => widget.state.signIn(_role, accountId: _account),
        ),
        SizedBox(height: 12),
      ],
      _button('Back to sign in', () {
        _password.text = widget.state.passwordFor(_account);
        _change('login');
      }),
    ],
    'recovered' => [
      _stateIcon(Icons.check_circle_outline_rounded),
      _title('You’re ready to return.'),
      _description(
        'The password recovery flow is complete. If your account matched, use your new password to sign in for this demo session.',
      ),
      SizedBox(height: 30),
      _button('Back to sign in', () {
        _password.text = 'Sarathy@123';
        _change('login');
      }),
    ],
    _ => [],
  };
  Widget _welcome(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        Positioned.fill(
          child: Image.asset('assets/school-buses.png', fit: BoxFit.cover),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: .45),
                  Color(0xff1f1f1f).withValues(alpha: .2),
                  Color(0xff1f1f1f),
                  Color(0xff1f1f1f),
                ],
                stops: const [0, .3, .72, 1],
              ),
            ),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, bounds) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: bounds.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Brand(light: true),
                            DemoPill(onDark: true),
                          ],
                        ),
                        Spacer(flex: 4),
                        SizedBox(height: 120),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.yellow,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            'SCHOOL TRANSPORT, TOGETHER',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        SizedBox(height: 18),
                        Text(
                          'Small journeys.\nBrighter futures.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 39,
                            height: 1.14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -1.5,
                          ),
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Connecting schools, staff and families.\nFor every safe arrival, every school day.',
                          style: TextStyle(
                            color: Color(0xffbcbfbd),
                            fontSize: 13,
                            height: 1.8,
                          ),
                        ),
                        SizedBox(height: 30),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => _change('login'),
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Let’s get started',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  SizedBox(width: 20),
                                  Icon(Icons.arrow_forward_rounded, size: 20),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 18),
                        Center(
                          child: Text(
                            '${widget.state.schoolName}\nFictional school · Interactive frontend demonstration',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xff9daba5),
                              fontSize: 9,
                              height: 1.8,
                            ),
                          ),
                        ),
                        SizedBox(height: 20),
                        Spacer(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
  Widget _eyebrow(String text) => Padding(
    padding: EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.w600,
        color: AppPalette.of(context).warning,
        letterSpacing: 1.3,
      ),
    ),
  );
  Widget _title(String text) => Text(
    text,
    style: Theme.of(context).textTheme.headlineLarge?.copyWith(height: 1.25),
  );
  Widget _description(String text) => Padding(
    padding: EdgeInsets.only(top: 12),
    child: Text(
      text,
      style: TextStyle(
        color: AppPalette.of(context).muted,
        fontSize: 12,
        height: 1.8,
      ),
    ),
  );
  Widget _button(String label, VoidCallback action, [IconData? icon]) =>
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: action,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: Text(label, textAlign: TextAlign.center)),
              if (icon != null) ...[SizedBox(width: 16), Icon(icon, size: 18)],
            ],
          ),
        ),
      );
  Widget _errorText() => _error.isEmpty
      ? SizedBox.shrink()
      : Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: Text(
            _error,
            style: TextStyle(
              color: AppPalette.of(context).danger,
              fontSize: 11,
            ),
          ),
        );
  Widget _demoNote(String text) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.yellow.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 10,
        height: 1.7,
        color: AppPalette.of(context).warning,
      ),
    ),
  );
  Widget _stateIcon(IconData icon) => Padding(
    padding: EdgeInsets.only(bottom: 24),
    child: CircleAvatar(
      radius: 38,
      backgroundColor: AppColors.yellow.withValues(alpha: .15),
      child: Icon(icon, color: AppPalette.of(context).warning, size: 40),
    ),
  );
}
