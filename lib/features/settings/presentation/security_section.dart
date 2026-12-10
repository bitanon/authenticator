import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../domain/app_settings.dart';
import 'settings_screen.dart';

/// Auto-lock, for every vault.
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
        Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: ChoiceField<Duration>(
            label: 'Lock when idle or in the background for',
            value: settings.lockAfter,
            options: {
              for (final choice in AppSettings.lockChoices)
                choice: durationLabel(choice),
            },
            onChanged: (choice) => save(settings.copyWith(lockAfter: choice)),
          ),
        ),
        SwitchListTile(
          secondary: Icon(AppIcon.lockTimer.data),
          title: const Text('Lock when leaving the app'),
          subtitle: const Text('Locks as soon as you switch away'),
          value: settings.lockOnLeave,
          onChanged: (on) => save(settings.copyWith(lockOnLeave: on)),
        ),
      ],
    );
  }
}
