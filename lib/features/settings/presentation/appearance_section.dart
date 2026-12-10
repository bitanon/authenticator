import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import 'settings_screen.dart';

/// The theme: the system's, light or dark.
class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return SettingsCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: ChoiceField<ThemeMode>(
            label: 'Theme',
            value: app.settings.theme,
            options: const {
              ThemeMode.system: 'System',
              ThemeMode.light: 'Light',
              ThemeMode.dark: 'Dark',
            },
            onChanged: (mode) => runAction(
              context,
              () => app.updateSettings(app.settings.copyWith(theme: mode)),
            ),
          ),
        ),
      ],
    );
  }
}
