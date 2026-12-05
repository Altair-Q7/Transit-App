import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import 'common_screens.dart';
import 'ui.dart';
import 'workspace_scope.dart';

class WorkspaceDestination {
  const WorkspaceDestination({
    required this.label,
    required this.icon,
    required this.subtitle,
  });
  final String label, subtitle;
  final IconData icon;
}

/// Native version of the website workspace: school identity, navigation,
/// breadcrumbs, page heading and content. Phones use a drawer; large screens
/// keep the same menu visible beside the page.
class WorkspaceScaffold extends StatelessWidget {
  const WorkspaceScaffold({
    super.key,
    required this.state,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    required this.child,
    this.pageActions = const [],
  });

  final AppState state;
  final List<WorkspaceDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final Widget child;
  final List<Widget> pageActions;

  @override
  Widget build(BuildContext context) {
    final current = destinations[selectedIndex];
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sidebar = _WorkspaceMenu(
      state: state,
      destinations: destinations,
      selectedIndex: selectedIndex,
      onSelect: onSelect,
      closeOnSelect: !wide,
    );
    return PopScope(
      canPop: selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onSelect(0);
      },
      child: Scaffold(
        drawer: wide
            ? null
            : Drawer(
                width:
                    MediaQuery.sizeOf(
                      context,
                    ).width.clamp(280, 360).toDouble() -
                    24,
                backgroundColor: Color(0xff1e2529),
                child: sidebar,
              ),
        appBar: AppBar(
          backgroundColor: dark ? Color(0xff242628) : Colors.white,
          toolbarHeight: 64,
          leading: wide
              ? null
              : Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Open navigation',
                    onPressed: () => Scaffold.of(context).openDrawer(),
                    icon: Icon(Icons.menu_rounded),
                  ),
                ),
          title: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Brand(),
          ),
          actions: [
            IconButton(
              tooltip: 'Notifications',
              onPressed: () =>
                  openPage(context, NotificationsScreen(state: state)),
              icon: Badge(
                isLabelVisible: state.unreadCount > 0,
                label: Text('${state.unreadCount}'),
                child: Icon(Icons.notifications_none_rounded),
              ),
            ),
            IconButton(
              tooltip: 'My profile',
              onPressed: () => openPage(context, ProfileScreen(state: state)),
              icon: CircleAvatar(
                radius: 16,
                backgroundColor: AppPalette.of(context).warningSurface,
                child: Text(
                  state.profileName
                      .split(' ')
                      .where((s) => s.isNotEmpty)
                      .take(2)
                      .map((s) => s[0])
                      .join(),
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.of(context).warning,
                  ),
                ),
              ),
            ),
            SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide) SizedBox(width: 270, child: sidebar),
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        wide ? 28 : 20,
                        16,
                        wide ? 28 : 20,
                        12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${state.schoolName}  ›  ${current.label}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: AppPalette.of(context).muted,
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            current.label,
                            key: ValueKey('workspace-page-title'),
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          SizedBox(height: 6),
                          Text(
                            current.subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppPalette.of(context).muted,
                            ),
                          ),
                          if (pageActions.isNotEmpty) ...[
                            SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: pageActions,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 1120),
                          child: WorkspacePageScope(
                            child: KeyedSubtree(
                              key: ValueKey(current.label),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceMenu extends StatelessWidget {
  const _WorkspaceMenu({
    required this.state,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    required this.closeOnSelect,
  });
  final AppState state;
  final List<WorkspaceDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final bool closeOnSelect;

  void _close(BuildContext context) {
    if (closeOnSelect) Navigator.of(context).pop();
  }

  void _utility(BuildContext context, Widget page) {
    _close(context);
    openPage(context, page);
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Color(0xff1e2529),
    child: SafeArea(
      child: ListView(
        key: ValueKey('workspace-navigation'),
        padding: EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Brand(light: true),
                ),
              ),
              if (closeOnSelect)
                IconButton(
                  tooltip: 'Close navigation',
                  onPressed: () => Navigator.of(context).pop(),
                  color: Colors.white70,
                  icon: Icon(Icons.close_rounded),
                ),
            ],
          ),
          SizedBox(height: 24),
          Container(
            padding: EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.school_outlined, color: AppColors.yellow, size: 22),
                SizedBox(height: 10),
                Text(
                  state.schoolName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  state.role?.label ?? 'Guest',
                  style: TextStyle(color: Color(0xffa3adb5), fontSize: 11),
                ),
              ],
            ),
          ),
          SizedBox(height: 24),
          Text(
            'WORKSPACE',
            style: TextStyle(
              color: Color(0xff99a4ad),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),
          SizedBox(height: 10),
          for (var i = 0; i < destinations.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: 5),
              child: _menuItem(
                key: ValueKey('workspace-nav-${destinations[i].label}'),
                label: destinations[i].label,
                icon: destinations[i].icon,
                selected: selectedIndex == i,
                onTap: () {
                  _close(context);
                  onSelect(i);
                },
              ),
            ),
          Divider(color: Colors.white12),
          _menuItem(
            label: 'My profile',
            icon: Icons.person_outline,
            onTap: () => _utility(context, ProfileScreen(state: state)),
          ),
          _menuItem(
            label: 'App preferences',
            icon: Icons.tune_rounded,
            onTap: () => _utility(context, SettingsScreen(state: state)),
          ),
          _menuItem(
            label: 'Help & support',
            icon: Icons.help_outline,
            onTap: () => _utility(context, HelpScreen(state: state)),
          ),
          SizedBox(height: 16),
          Text(
            'Fictional school · Local demonstration',
            style: TextStyle(color: Color(0xff99a4ad), fontSize: 10),
          ),
          SizedBox(height: 16),
          Text(
            state.profileName,
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 8),
          _menuItem(
            label: 'Sign out',
            icon: Icons.logout_rounded,
            onTap: () {
              _close(context);
              state.signOut();
            },
          ),
        ],
      ),
    ),
  );

  Widget _menuItem({
    Key? key,
    required String label,
    required IconData icon,
    bool selected = false,
    required VoidCallback onTap,
  }) => Material(
    color: selected ? AppColors.yellow : Colors.transparent,
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      key: key,
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? AppColors.ink : Color(0xffb4bdc4),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? AppColors.ink : Color(0xffc9d0d5),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
