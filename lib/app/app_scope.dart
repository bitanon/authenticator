import 'package:material_ui/material_ui.dart';

import 'app_controller.dart';
import 'shell/shell_state.dart';

/// Gives the widget tree the [AppController] and the [ShellState]. A widget
/// that reads either rebuilds when it changes, so a `const` screen inside a
/// route still shows the latest state.
class AppScope extends InheritedNotifier<Listenable> {
  AppScope({
    super.key,
    required this.app,
    required this.shell,
    required super.child,
  }) : super(notifier: Listenable.merge([app, shell]));

  final AppController app;
  final ShellState shell;

  static AppScope _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  static AppController appOf(BuildContext context) => _of(context).app;
  static ShellState shellOf(BuildContext context) => _of(context).shell;
}
