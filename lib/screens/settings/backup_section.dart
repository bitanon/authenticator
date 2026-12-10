import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../shared/actions.dart';
import '../../shared/app_icons.dart';
import '../../shared/overlays.dart';
import '../../shared/prompts/back_up.dart';
import '../../utils/format.dart';
import 'settings_screen.dart';

/// Backing up every vault, the backup reminder, restoring, and Archived
/// vaults, which opens only from here. Shown while the app is unlocked.
class BackupSection extends StatelessWidget {
  const BackupSection({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final settings = app.settings;
    final archived = app.archivedVaults.length;
    return SettingsCard(
      children: [
        ActionRow(
          AppActions.backUpAll,
          onTap: () => backUpAllVaults(context),
          subtitle:
              '${countLabel(app.data.vaults.length, 'vault')} in one file '
              'that opens with your passphrase',
        ),
        SwitchListTile(
          secondary: const SettingIcon(AppIcon.reminder),
          title: const Text('Backup reminder'),
          subtitle: const Text('When something changed since the last backup'),
          value: settings.backupReminder,
          onChanged: (on) => runAction(
            context,
            () => app.updateSettings(settings.copyWith(backupReminder: on)),
          ),
        ),
        ActionRow(
          AppActions.restoreBackup,
          onTap: () => shell.open(const AppPage.restore()),
          subtitle: 'Choose which vaults and accounts to restore',
        ),
        ActionRow(
          AppActions.archivedVaults,
          onTap: () => shell.open(const AppPage.archivedVaults()),
          value: archived == 0 ? 'None' : countLabel(archived, 'vault'),
        ),
      ],
    );
  }
}
