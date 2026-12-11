import 'package:material_ui/material_ui.dart';

import '../../../logic/accounts/export_codes.dart';
import '../../../logic/state/app_pages.dart';
import '../../../logic/state/app_scope.dart';
import '../../../models/vault_data.dart';
import '../../../shared/actions.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/overlays.dart';
import '../../../shared/prompts/archive_vault.dart';
import '../../../shared/prompts/passphrase_prompt.dart';
import '../../../shared/prompts/vault_name_prompt.dart';
import '../../../shared/theme/tokens.dart';
import '../../../utils/format.dart';
import '../settings_screen.dart';
import 'vault_color_prompt.dart';

/// Settings for the vault on screen.
class VaultSection extends StatelessWidget {
  const VaultSection({super.key, required this.vault});

  final Vault vault;

  @override
  Widget build(BuildContext context) {
    final shell = AppScope.shellOf(context);
    return SettingsCard(
      children: [
        ActionRow(
          AppActions.rename,
          onTap: () => renameVault(context, vault.record),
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
            if (!hasExportCodes(accounts)) {
              return showSnack(
                context,
                "These accounts can't go in a transfer QR code, such as "
                'Steam accounts or codes that don\'t change every 30 '
                'seconds. Export them one at a time from their details.',
              );
            }
            if (await confirmAccess(context, action: 'Export accounts')) {
              shell.open(AppPage.export(accounts));
            }
          },
        ),
        ActionRow(
          AppActions.archivedAccounts,
          onTap: () => shell.open(const AppPage.archivedAccounts()),
          value: switch (vault.contents.archived.length) {
            0 => 'Empty',
            final count => countLabel(count, 'account'),
          },
        ),
        ActionRow(
          AppActions.archiveVault,
          onTap: () => archiveVault(context, vault.record),
          plain: true,
        ),
      ],
    );
  }
}
