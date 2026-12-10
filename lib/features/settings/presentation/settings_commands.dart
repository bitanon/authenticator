import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/command_palette.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../../vault/model/app_settings.dart';

/// Settings the command palette can change, such as "Theme: Dark", with
/// the current choice marked. Like Settings, it shows only the theme while
/// the app is locked.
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
  String turn(bool on, String setting) =>
      '${on ? 'Turn off' : 'Turn on'} $setting';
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
    if (app.isUnlocked) ...[
      for (final after in AppSettings.lockChoices)
        choice(
          'Auto-lock: ${spokenDuration(after)}',
          AppIcon.timer,
          settings.lockAfter == after,
          settings.copyWith(lockAfter: after),
        ),
      Command(
        turn(settings.lockOnLeave, 'lock when leaving the app'),
        AppIcon.lockTimer,
        () => save(settings.copyWith(lockOnLeave: !settings.lockOnLeave)),
      ),
      Command(
        turn(settings.backupReminder, 'backup reminder'),
        AppIcon.reminder,
        () => save(settings.copyWith(backupReminder: !settings.backupReminder)),
      ),
    ],
  ];
}
