import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/format.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../backup/presentation/restore/restore_wizard.dart';
import '../../vault/presentation/deleted_vaults_screen.dart';
import 'settings_screen.dart';

/// Backing up every vault, when there are any, restoring, and Deleted
/// vaults, which opens only from here.
class BackupSection extends StatelessWidget {
  const BackupSection({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return SettingsCard(
      children: [
        if (app.hasVaults)
          ListTile(
            leading: Icon(AppActions.backUpAll.icon.data),
            title: Text(AppActions.backUpAll.label),
            subtitle: Text(
              '${countLabel(app.vaults.length, 'vault')} in one file, under '
              'a password you choose',
            ),
            onTap: () => backUpAllVaults(context),
          ),
        ListTile(
          leading: Icon(AppActions.restoreBackup.icon.data),
          title: Text(AppActions.restoreBackup.label),
          subtitle: const Text('Choose which vaults and accounts to bring'),
          onTap: () => AppScope.shellOf(context).open(restorePage),
        ),
        ListTile(
          leading: Icon(AppActions.deletedVaults.icon.data),
          title: Text(AppActions.deletedVaults.label),
          subtitle: Text(
            app.deletedVaults.isEmpty
                ? 'None'
                : '${countLabel(app.deletedVaults.length, 'vault')}, kept '
                      'until you delete them forever',
          ),
          onTap: () => AppScope.shellOf(context).open(deletedVaultsPage),
        ),
      ],
    );
  }
}
