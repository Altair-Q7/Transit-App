import 'package:flutter/widgets.dart';

/// Primary workspace pages provide content under the shared header. Pushed
/// detail/form routes live outside this scope and retain their own app bars.
class WorkspacePageScope extends InheritedWidget {
  const WorkspacePageScope({super.key, required super.child});

  static bool embeddedOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkspacePageScope>() != null;

  @override
  bool updateShouldNotify(WorkspacePageScope oldWidget) => false;
}
