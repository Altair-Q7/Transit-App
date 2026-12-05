import 'package:flutter/material.dart';
import '../core/theme.dart';
import 'workspace_scope.dart';
import 'app_scope.dart';
export '../core/theme.dart';

class Brand extends StatelessWidget {
  const Brand({super.key, this.large = false, this.light = false});
  final bool large, light;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Image.asset(
        'assets/brand-mark.png',
        width: large ? 52 : 34,
        height: large ? 56 : 38,
        fit: BoxFit.contain,
      ),
      SizedBox(width: 10),
      MediaQuery.withNoTextScaling(
        child: Text(
          'Sarathy',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: large ? 32 : 23,
            letterSpacing: -1.2,
            color: light ? Colors.white : null,
          ),
        ),
      ),
    ],
  );
}

class DemoPill extends StatelessWidget {
  const DemoPill({super.key, this.onDark = false});
  final bool onDark;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color:
          (onDark ? AppPalette.night : AppPalette.of(context)).warningSurface,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Text(
      AppScope.maybeOf(context)?.serverMode == true
          ? (AppScope.of(context).persistentDemo
                ? 'PERMANENT DEMO'
                : 'SCHOOL WORKSPACE')
          : 'FICTIONAL DEMO',
      style: TextStyle(
        fontSize: 8,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
        color: (onDark ? AppPalette.night : AppPalette.of(context)).warning,
      ),
    ),
  );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final lower = label.toLowerCase();
    final color =
        lower.contains('inactive') ||
            lower.contains('reject') ||
            lower.contains('restrict') ||
            lower.contains('expired') ||
            lower.contains('suspend') ||
            lower.contains('breakdown') ||
            lower.contains('overdue') ||
            lower.contains('cancel')
        ? palette.danger
        : lower.startsWith('not ') ||
              lower.contains('unverified') ||
              lower.contains('pending') ||
              lower.contains('review') ||
              lower.contains('delay') ||
              lower.contains('scheduled') ||
              lower.contains('mainten') ||
              lower.contains('traffic')
        ? palette.warning
        : lower.contains('active') ||
              lower.contains('ready') ||
              lower.contains('schedule') ||
              lower.contains('complete') ||
              lower.contains('verified') ||
              lower.contains('operational') ||
              lower.contains('resolved')
        ? palette.success
        : palette.info;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color == palette.danger
            ? palette.dangerSurface
            : color == palette.warning
            ? palette.warningSurface
            : color == palette.success
            ? palette.successSurface
            : palette.infoSurface,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: 24, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(action!, style: TextStyle(fontSize: 11)),
          ),
      ],
    ),
  );
}

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(padding: padding, child: child),
    ),
  );
}

class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.children = const [],
  });
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final embedded = WorkspacePageScope.embeddedOf(context);
    final body = ListView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        if (embedded && actions != null) Wrap(spacing: 8, children: actions!),
        if (subtitle != null)
          Padding(
            padding: EdgeInsets.only(bottom: 20),
            child: Text(
              subtitle!,
              style: TextStyle(color: AppPalette.of(context).muted),
            ),
          ),
        ...children,
      ],
    );
    return embedded
        ? body
        : Scaffold(
            appBar: AppBar(title: Text(title), actions: actions),
            body: body,
          );
  }
}

void showFeedback(BuildContext context, String message) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(message)));
String shortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';
String timeLabel(DateTime d) =>
    '${(d.hour % 12 == 0 ? 12 : d.hour % 12).toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
void openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
  });
  final String title, message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: 40),
    child: Column(
      children: [
        Icon(icon, size: 48, color: AppPalette.of(context).muted),
        SizedBox(height: 16),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppPalette.of(context).muted),
        ),
      ],
    ),
  );
}
