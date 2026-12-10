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
        ListTile(
          leading: SettingIcon(AppActions.backUpAll.icon),
          title: Text(AppActions.backUpAll.label),
          subtitle: Text(
            '${countLabel(app.data.vaults.length, 'vault')} in one file that '
            'opens with your passphrase',
          ),
          trailing: const SettingTrailing(),
          onTap: () => backUpAllVaults(context),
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
        ListTile(
          leading: SettingIcon(AppActions.restoreBackup.icon),
          title: Text(AppActions.restoreBackup.label),
          subtitle: const Text('Choose which vaults and accounts to restore'),
          trailing: const SettingTrailing(),
          onTap: () => shell.open(restorePage),
        ),
        ListTile(
          leading: SettingIcon(AppActions.archivedVaults.icon),
          title: Text(AppActions.archivedVaults.label),
          trailing: SettingTrailing(
            value: archived == 0 ? 'None' : countLabel(archived, 'vault'),
          ),
          onTap: () => shell.open(archivedVaultsPage),
        ),
      ],
    );
  }
}
