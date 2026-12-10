import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../backup/presentation/restore/restore_wizard.dart';
import '../../vault/presentation/archived_vaults_screen.dart';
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
          onTap: () => shell.open(restorePage),
          subtitle: 'Choose which vaults and accounts to restore',
        ),
        ActionRow(
          AppActions.archivedVaults,
          onTap: () => shell.open(archivedVaultsPage),
          value: archived == 0 ? 'None' : countLabel(archived, 'vault'),
        ),
      ],
    );
  }
}
