import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/layout.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../backup/presentation/restore/restore_wizard.dart';
import '../../../settings/presentation/settings_screen.dart';
import '../../../unlock/presentation/create_vault.dart';
import '../deleted_vaults_screen.dart';
import 'vault_card.dart';

/// The start screen on phones and mid-size windows: every vault, then
/// Deleted vaults, New vault and Restore.
class VaultsScreen extends StatelessWidget {
  const VaultsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final theme = context.theme;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: Space.md),
      children: [
        ResponsiveBody(
          maxWidth: 560,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.md,
            children: [
              Row(
                spacing: Space.sm,
                children: [
                  Icon(AppIcon.brand.data, color: theme.ring),
                  Expanded(child: Text('Bitanon', style: theme.title)),
                  IconSquareButton.action(
                    AppActions.settings,
                    onPressed: () => shell.open(settingsPage),
                  ),
                ],
              ),
              Semantics(
                container: true,
                header: true,
                child: Text('Vaults', style: theme.display),
              ),
              const SizedBox(height: Space.xs),
              for (final vault in app.vaults)
                VaultCard(
                  vault: vault,
                  open: vault.id == app.openId,
                  accountCount: app.accounts.length,
                  onTap: () => shell.selectVault(vault.id),
                ),
              if (app.deletedVaults.isNotEmpty) const DeletedVaultsTile(),
              const SizedBox(height: Space.sm),
              FilledButton.icon(
                icon: Icon(AppActions.newVault.icon.data),
                label: Text(AppActions.newVault.label),
                onPressed: () => shell.open(createVaultPage),
              ),
              OutlinedButton.icon(
                icon: Icon(AppActions.restoreBackup.icon.data),
                label: Text(AppActions.restoreBackup.label),
                onPressed: () => shell.open(restorePage),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
