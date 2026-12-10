import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/actions.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../accounts/presentation/export_screen.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../../vault/domain/vault_data.dart';
import '../../vault/presentation/trash_screen.dart';
import '../../vault/presentation/vault_list/vault_menu.dart';
import '../../vault/presentation/vault_name_prompt.dart';
import 'settings_screen.dart';
import 'vault_color.dart';

/// Settings for the vault on screen.
class VaultSection extends StatelessWidget {
  const VaultSection({super.key, required this.vault});

  final Vault vault;

  @override
  Widget build(BuildContext context) {
    final shell = AppScope.shellOf(context);
    ListTile row(AppAction action, VoidCallback onTap, {String? value}) =>
        ListTile(
          leading: SettingIcon(action.icon),
          title: Text(action.label),
          trailing: SettingTrailing(value: value),
          onTap: onTap,
        );
    return SettingsCard(
      children: [
        row(
          AppActions.rename,
          () => renameVault(context, vault.record),
          value: vault.name,
        ),
        ListTile(
          leading: const SettingIcon(AppIcon.color),
          title: const Text('Color'),
          trailing: SettingTrailing(
            swatch: ColorDot(
              index: vaultColorIndex(vault.id, vault.record.color),
            ),
          ),
          onTap: () => chooseVaultColor(context, vault.record),
        ),
        ListTile(
          leading: SettingIcon(AppActions.export.icon),
          title: const Text('Export accounts'),
          trailing: const SettingTrailing(),
          onTap: () async {
            final accounts = vault.contents.accounts;
            if (accounts.isEmpty) {
              return showSnack(context, 'This vault has no accounts yet.');
            }
            if (await confirmAccess(context, action: 'Export accounts')) {
              shell.open(exportPage(accounts));
            }
          },
        ),
        row(
          AppActions.trash,
          () => shell.open(trashPage),
          value: switch (vault.contents.trash.length) {
            0 => 'Empty',
            final count => countLabel(count, 'account'),
          },
        ),
        ListTile(
          leading: SettingIcon(AppActions.archiveVault.icon, plain: true),
          title: Text(AppActions.archiveVault.label),
          trailing: const SettingTrailing(),
          onTap: () => archiveVault(context, vault.record),
        ),
      ],
    );
  }
}
