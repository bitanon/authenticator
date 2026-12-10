import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../domain/app_settings.dart';
import 'clock_row.dart';
import 'settings_screen.dart';

/// Auto-lock for every vault, and whether codes follow network time.
class SecuritySection extends StatelessWidget {
  const SecuritySection({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final settings = app.settings;
    void save(AppSettings next) =>
        runAction(context, () => app.updateSettings(next));
    return SettingsCard(
      children: [
        ListTile(
          leading: const SettingIcon(AppIcon.timer),
          title: const Text('Auto-lock'),
          subtitle: const Text('When idle or in the background'),
          trailing: SettingTrailing(value: durationLabel(settings.lockAfter)),
          onTap: () async {
            final choice = await _chooseLockAfter(context, settings.lockAfter);
            if (choice != null) save(settings.copyWith(lockAfter: choice));
          },
        ),
        SwitchListTile(
          secondary: const SettingIcon(AppIcon.lockTimer),
          title: const Text('Lock when leaving the app'),
          subtitle: const Text('Locks as soon as you switch away'),
          value: settings.lockOnLeave,
          onChanged: (on) => save(settings.copyWith(lockOnLeave: on)),
        ),
        const ClockRow(),
      ],
    );
  }
}

/// Asks how long a vault stays open while idle or in the background, with
/// [current] chosen. Choosing closes the prompt.
Future<Duration?> _chooseLockAfter(BuildContext context, Duration current) =>
    showAdaptive<Duration>(
      context,
      title: 'Auto-lock',
      message: 'Locks every vault after this long idle or in the background.',
      builder: (context) => RadioGroup<Duration>(
        groupValue: current,
        onChanged: (choice) => Navigator.pop(context, choice),
        child: Column(
          children: [
            for (final choice in AppSettings.lockChoices)
              RadioListTile<Duration>(
                value: choice,
                autofocus: choice == current,
                title: Text(spokenDuration(choice)),
              ),
          ],
        ),
      ),
    );
