import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/command_palette.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../domain/app_settings.dart';

/// Settings the command palette can change, such as "Theme: Dark", with
/// the current choice marked. Like Settings, it leaves out what locks
/// vaults until there is a vault.
List<Command> settingsCommands(BuildContext context) {
  final app = AppScope.appOf(context);
  final settings = app.settings;
  void save(AppSettings next) =>
      runAction(context, () => app.updateSettings(next));
  Command choice(String label, AppIcon icon, bool current, AppSettings next) =>
      Command(
        label,
        icon,
        () => save(next),
        hint: current ? 'Current' : null,
      );
  String turn(bool on) => on ? 'turn off' : 'turn on';
  return [
    for (final (mode, name) in const [
      (ThemeMode.system, 'System'),
      (ThemeMode.light, 'Light'),
      (ThemeMode.dark, 'Dark'),
    ])
      choice(
        'Theme: $name',
        AppIcon.theme,
        settings.theme == mode,
        settings.copyWith(theme: mode),
      ),
    if (app.hasVaults) ...[
      for (final after in AppSettings.lockChoices)
        choice(
          'Auto-lock: ${spokenDuration(after)}',
          AppIcon.timer,
          settings.lockAfter == after,
          settings.copyWith(lockAfter: after),
        ),
      Command(
        'Lock when leaving the app: ${turn(settings.lockOnLeave)}',
        AppIcon.lockTimer,
        () => save(settings.copyWith(lockOnLeave: !settings.lockOnLeave)),
      ),
      Command(
        'Backup reminder: ${turn(settings.backupReminder)}',
        AppIcon.reminder,
        () => save(settings.copyWith(backupReminder: !settings.backupReminder)),
      ),
    ],
  ];
}
