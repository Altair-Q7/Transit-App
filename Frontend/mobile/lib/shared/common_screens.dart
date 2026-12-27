import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import 'ui.dart';
import '../features/account/staff_documents_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => AppPage(
      title: 'Your updates',
      subtitle: 'Trip news, with the details that matter.',
      actions: [
        TextButton(onPressed: state.markAllRead, child: Text('Read all')),
      ],
      children: [
        if (state.visibleNotifications.isEmpty)
          EmptyState(
            title: 'All caught up',
            message: 'New trip updates will appear here.',
          ),
        ...state.visibleNotifications.map(
          (n) => Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: SurfaceCard(
              onTap: () async => state.markNotificationRead(n.id),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor:
                        (n.read
                                ? AppPalette.of(context).muted
                                : AppColors.yellow)
                            .withValues(alpha: .15),
                    child: Icon(
                      n.read
                          ? Icons.notifications_none_rounded
                          : Icons.notifications_active_outlined,
                      color: n.read
                          ? AppPalette.of(context).muted
                          : AppPalette.of(context).warning,
                      size: 21,
                    ),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          n.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        SizedBox(height: 7),
                        Text(
                          n.message,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppPalette.of(context).muted,
                          ),
                        ),
                        SizedBox(height: 10),
                        Text(
                          '${shortDate(n.time)} · ${timeLabel(n.time)}',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppPalette.of(context).muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!n.read)
                    Padding(
                      padding: EdgeInsets.only(left: 8, top: 6),
                      child: CircleAvatar(
                        radius: 3,
                        backgroundColor: AppColors.yellow,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class AnnouncementsScreen extends StatelessWidget {
  const AnnouncementsScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => AppPage(
    title: 'School notices',
    subtitle: 'From ${state.schoolName}',
    children: [
      DemoPill(),
      SizedBox(height: 20),
      ...state.visibleAnnouncements.map(
        (a) => Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    Icon(
                      Icons.campaign_outlined,
                      color: AppPalette.of(context).warning,
                    ),
                    StatusChip(a.audience),
                  ],
                ),
                SizedBox(height: 16),
                Text(a.title, style: Theme.of(context).textTheme.titleMedium),
                SizedBox(height: 10),
                Text(
                  a.message,
                  style: TextStyle(
                    color: AppPalette.of(context).muted,
                    fontSize: 12,
                    height: 1.8,
                  ),
                ),
                Divider(),
                Text(
                  '${shortDate(a.time)} · ${timeLabel(a.time)}\nIssued by the School Administrator',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppPalette.of(context).muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => AppPage(
      title: 'My profile',
      children: [
        SizedBox(height: 14),
        Center(
          child: CircleAvatar(
            radius: 40,
            backgroundColor: AppColors.yellow,
            child: Text(
              state.profileName.split(' ').map((e) => e[0]).take(2).join(),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
        SizedBox(height: 18),
        Center(
          child: Text(
            state.profileName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Center(
          child: Text(
            state.role?.label ?? '',
            style: TextStyle(color: AppPalette.of(context).muted),
          ),
        ),
        SizedBox(height: 10),
        Center(child: DemoPill()),
        SizedBox(height: 28),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detail(context, 'School', state.schoolName),
              _detail(context, 'School ID', state.schoolId),
              _detail(context, 'Account', state.accountId),
              if (state.role == UserRole.driver ||
                  state.role == UserRole.attendant ||
                  state.role == UserRole.fleetManager)
                _detail(
                  context,
                  'Verification',
                  state.member(state.accountId).status,
                ),
              if (state.role == UserRole.parent)
                _detail(
                  context,
                  'Approved links',
                  '${state.approvedChildren.length} ${state.approvedChildren.length == 1 ? 'child' : 'children'} · school approved',
                ),
            ],
          ),
        ),
        SectionHeading('Your account'),
        if ([
          UserRole.driver,
          UserRole.attendant,
          UserRole.fleetManager,
        ].contains(state.role)) ...[
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Icons.badge_outlined),
              title: Text('My profile & documents'),
              subtitle: Text('Submission, licence expiry and school review'),
              trailing: Icon(Icons.chevron_right),
              onTap: () async =>
                  openPage(context, StaffDocumentsScreen(state: state)),
            ),
          ),
          SizedBox(height: 12),
        ],
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.lock_outline_rounded),
                title: Text('Change password', style: TextStyle(fontSize: 13)),
                trailing: Icon(Icons.chevron_right),
                onTap: () async =>
                    openPage(context, ChangePasswordScreen(state: state)),
              ),
              ListTile(
                leading: Icon(Icons.settings_outlined),
                title: Text('Preferences', style: TextStyle(fontSize: 13)),
                trailing: Icon(Icons.chevron_right),
                onTap: () async =>
                    openPage(context, SettingsScreen(state: state)),
              ),
              ListTile(
                leading: Icon(Icons.support_agent_outlined),
                title: Text('Help & support', style: TextStyle(fontSize: 13)),
                trailing: Icon(Icons.chevron_right),
                onTap: () async => openPage(context, HelpScreen(state: state)),
              ),
            ],
          ),
        ),
        SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () async {
            Navigator.of(context).popUntil((r) => r.isFirst);
            state.signOut();
          },
          icon: Icon(Icons.logout_rounded, size: 18),
          label: Text('Sign out / switch demo account'),
        ),
      ],
    ),
  );
  Widget _detail(BuildContext context, String title, String value) => Padding(
    padding: EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 10, color: AppPalette.of(context).muted),
        ),
        SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    ),
  );
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => AppPage(
      title: 'Make it yours',
      subtitle: 'Your display and notification preferences.',
      children: [
        SectionHeading('Appearance & updates'),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                secondary: Icon(Icons.dark_mode_outlined),
                title: Text('Dark appearance', style: TextStyle(fontSize: 13)),
                subtitle: Text(
                  'A quieter view after school hours',
                  style: TextStyle(fontSize: 10),
                ),
                value: state.darkMode,
                onChanged: state.setDarkMode,
              ),
              SwitchListTile(
                secondary: Icon(Icons.notifications_outlined),
                title: Text(
                  'Notification preferences',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  'In-app history is always retained',
                  style: TextStyle(fontSize: 10),
                ),
                value: state.notificationsEnabled,
                onChanged: state.setNotifications,
              ),
            ],
          ),
        ),
        if (!state.serverMode) SectionHeading('Demonstration controls'),
        if (!state.serverMode)
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(Icons.wifi_rounded),
                  title: Text(
                    'Simulated connection',
                    style: TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    state.connected
                        ? 'Online · actions and route simulation available'
                        : 'Offline · last known position only',
                    style: TextStyle(fontSize: 10),
                  ),
                  value: state.connected,
                  onChanged: state.setConnected,
                ),
                ListTile(
                  leading: Icon(Icons.timer_outlined),
                  title: Text(
                    'Simulate session expiry',
                    style: TextStyle(fontSize: 13),
                  ),
                  onTap: () async {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    state.signOut();
                    showFeedback(
                      context,
                      'Demo session expired. Sign in again to continue.',
                    );
                  },
                ),
                ListTile(
                  leading: Icon(Icons.restart_alt_rounded),
                  title: Text(
                    'Reset demo workspace',
                    style: TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    'Restore the original fictional records',
                    style: TextStyle(fontSize: 10),
                  ),
                  onTap: () async {
                    final result = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text('Start fresh?'),
                        content: Text(
                          'This clears this device’s saved demo changes and restores the fictional school and original account passwords.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () async =>
                                Navigator.pop(context, false),
                            child: Text('Keep exploring'),
                          ),
                          FilledButton(
                            onPressed: () async => Navigator.pop(context, true),
                            child: Text('Reset demo'),
                          ),
                        ],
                      ),
                    );
                    if (result == true && context.mounted) {
                      Navigator.of(context).popUntil((r) => r.isFirst);
                      state.resetDemo();
                    }
                  },
                ),
              ],
            ),
          ),
        SectionHeading('About Sarathy'),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Brand(),
              SizedBox(height: 14),
              Text(
                'Safe journeys. Connected school communities.',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              SizedBox(height: 10),
              Text(
                state.serverMode
                    ? 'Sarathy · Connected school transport\nSchool data is saved on the server. St. Carlos is a permanent fictional testing school. Driver GPS runs only during assigned active trips, with an Android foreground notification. Parents see only approved child routes.'
                    : 'Sarathy offline demonstration\nFictional school and people. Changes are saved on this device and shared across demo role logins. They remain after restarting until you reset the demo. Maps, verification codes and connectivity are simulated; no real location or external messages are sent.',
                style: TextStyle(
                  fontSize: 11,
                  color: AppPalette.of(context).muted,
                  height: 1.8,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.state});
  final AppState state;
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final old = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();
  String error = '';
  @override
  void dispose() {
    old.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Change password',
    subtitle: 'Update your account password.',
    children: [
      TextField(
        controller: old,
        obscureText: true,
        decoration: InputDecoration(labelText: 'Current password'),
      ),
      SizedBox(height: 16),
      TextField(
        controller: password,
        obscureText: true,
        decoration: InputDecoration(labelText: 'New password'),
      ),
      SizedBox(height: 16),
      TextField(
        controller: confirm,
        obscureText: true,
        decoration: InputDecoration(labelText: 'Confirm new password'),
      ),
      SizedBox(height: 12),
      Text(
        'At least 8 characters, a number and a special character.',
        style: TextStyle(fontSize: 11, color: AppPalette.of(context).muted),
      ),
      SizedBox(height: 18),
      if (error.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Text(
            error,
            style: TextStyle(
              color: AppPalette.of(context).danger,
              fontSize: 12,
            ),
          ),
        ),
      FilledButton(
        onPressed: () async {
          if (password.text != confirm.text) {
            setState(() => error = 'The new passwords must match.');
            return;
          }
          final e = await widget.state.changePassword(old.text, password.text);
          if (!context.mounted) return;
          if (e != null) {
            setState(() => error = e);
            return;
          }
          Navigator.pop(context);
          showFeedback(context, 'Demo password updated on this device.');
        },
        child: Text('Update password'),
      ),
    ],
  );
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key, required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Here to help',
    subtitle: 'Answers for a smoother school journey.',
    children: [
      SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.support_agent_rounded,
              size: 34,
              color: AppPalette.of(context).warning,
            ),
            SizedBox(height: 14),
            Text(
              state.schoolName,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            SizedBox(height: 8),
            Text(
              'Transport office\ntransport@stcarlos.example\n+91 484 555 0100',
              style: TextStyle(
                color: AppPalette.of(context).muted,
                fontSize: 12,
                height: 1.9,
              ),
            ),
            SizedBox(height: 12),
            DemoPill(),
          ],
        ),
      ),
      SectionHeading('Good to know'),
      ...const [
        (
          'How do I switch demo roles?',
          'Open your profile and sign out. Choose another role and account. All roles use the same saved school on this device. Trip confirmations, notices and reports remain after signing out or restarting, until you reset the demo.',
        ),
        (
          'Why can’t I start my trip?',
          'The assigned driver and attendant must each sign in and confirm presence. Vehicle documents, school approval and staff eligibility must be valid, with no conflicting assignments.',
        ),
        (
          'How does bus tracking work here?',
          'Connected mode uses OpenStreetMap vector maps and the assigned driver’s GPS during active trips. Offline preview mode uses illustrated routes. Last known locations are timestamped.',
        ),
        (
          'How can I add a child?',
          'Contact your school. Only a School Administrator can create or approve parent–child relationships.',
        ),
        (
          'Who approves documents?',
          'The School Administrator reviews and verifies documents. A document upload or renewal does not automatically grant operational approval.',
        ),
      ].map(
        (e) => Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: SurfaceCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              title: Text(
                e.$1,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              ),
              childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 18),
              children: [
                Text(
                  e.$2,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppPalette.of(context).muted,
                    height: 1.8,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
