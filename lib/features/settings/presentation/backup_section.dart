import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/format.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../backup/presentation/restore/restore_wizard.dart';
import 'settings_screen.dart';

/// Backing up every vault, and restoring.
class BackupSection extends StatelessWidget {
  const BackupSection({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return SettingsCard(
      children: [
        ListTile(
          leading: Icon(AppActions.backUpAll.icon.data),
          title: Text(AppActions.backUpAll.label),
          subtitle: Text(
            '${countLabel(app.vaults.length, 'vault')} in one file, under a '
            'password you choose',
          ),
          enabled: app.hasVaults,
          onTap: () => backUpAllVaults(context),
        ),
        ListTile(
          leading: Icon(AppActions.restoreBackup.icon.data),
          title: Text(AppActions.restoreBackup.label),
          subtitle: const Text('Choose which vaults and accounts to bring'),
          onTap: () => AppScope.shellOf(context).open(restorePage),
        ),
      ],
    );
  }
}
