import 'package:flutter/material.dart';
import 'core/theme.dart';
import 'data/app_state.dart';
import 'data/models.dart';
import 'features/auth/auth_screen.dart';
import 'features/manager/manager_screens.dart';
import 'features/trip_roles/role_screens.dart';
import 'shared/app_scope.dart';
import 'shared/connection_banner.dart';
import 'features/school_admin/school_admin_screen.dart';
import 'features/account/pending_staff_screen.dart';

class SarathyApp extends StatefulWidget {
  const SarathyApp({super.key, this.state});
  final AppState? state;
  @override
  State<SarathyApp> createState() => _SarathyAppState();
}

class _SarathyAppState extends State<SarathyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    state.appForeground = lifecycle == AppLifecycleState.resumed;
    if (state.appForeground && state.serverMode && state.role != null) {
      state.refreshWorkspace();
    }
  }

  late final AppState state = widget.state ?? AppState();
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.state == null) state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
    child: ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'Sarathy · School Transport',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(false),
        darkTheme: buildTheme(true),
        themeMode: state.darkMode ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => Column(
          children: [
            ConnectionBanner(state: state),
            Expanded(child: child ?? const SizedBox.shrink()),
          ],
        ),
        home: !state.isStaffWorkspaceEligible
            ? PendingStaffScreen(state: state)
            : switch (state.role) {
                UserRole.schoolAdmin => SchoolAdminScreen(state: state),
                UserRole.fleetManager => FleetManagerHomeScreen(state: state),
                UserRole.driver => DriverHomeScreen(state: state),
                UserRole.attendant => AttendantHomeScreen(state: state),
                UserRole.parent => ParentHomeScreen(state: state),
                null => AuthScreen(state: state),
              },
      ),
    ),
  );
}
