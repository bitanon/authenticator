import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/actions.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../accounts/presentation/export_screen.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../unlock/data/secure_key_store.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../../vault/domain/vault.dart';
import '../../vault/presentation/trash_screen.dart';
import '../../vault/presentation/vault_list/vault_menu.dart';
import 'change_passphrase_form.dart';
import 'settings_screen.dart';

/// Settings for the open vault.
class VaultSection extends StatelessWidget {
  const VaultSection({super.key, required this.vault});

  final VaultRecord vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final theme = context.theme;
    ListTile row(AppAction action, VoidCallback onTap, {String? detail}) =>
        ListTile(
          leading: Icon(action.icon.data),
          title: Text(action.label),
          subtitle: detail == null ? null : Text(detail),
          onTap: onTap,
        );
    return SettingsCard(
      children: [
        row(AppActions.lock, app.session.lock),
        row(AppActions.rename, () => renameVault(context, vault)),
        ListTile(
          leading: Icon(AppIcon.passphrase.data),
          title: const Text('Change passphrase'),
          onTap: () => changePassphrase(context),
        ),
        if (SecureKeyStore.supportsBiometricCache)
          SwitchListTile(
            secondary: Icon(AppIcon.biometric.data),
            title: const Text('Biometric unlock'),
            value: app.biometricEnabled,
            onChanged: (on) => on
                ? offerBiometricUnlock(context, reportUnavailable: true)
                : askPassphrase(
                    context,
                    title: 'Turn off biometric unlock?',
                    message:
                        'Enter the passphrase of ${vault.name} to turn it '
                        'off. The copy of its key is removed from this device.',
                    action: 'Turn off',
                    icon: AppIcon.biometric,
                    onSubmit: app.vaultActions.disableBiometric,
                  ),
          ),
        row(
          AppActions.backUp,
          () => backUpOpenVault(context),
          detail: 'Saves this vault in a file that opens with its passphrase',
        ),
        row(AppActions.export, () async {
          if (app.accounts.isEmpty) {
            return showSnack(context, 'This vault has no accounts yet.');
          }
          if (await confirmVaultAccess(context)) {
            shell.open(exportPage(app.accounts));
          }
        }, detail: 'Transfer codes for another app'),
        row(
          AppActions.trash,
          () => shell.open(trashPage),
          detail: app.trash.isEmpty ? 'Empty' : '${app.trash.length} deleted',
        ),
        ListTile(
          leading: Icon(AppActions.delete.icon.data, color: theme.danger),
          title: Text(
            'Delete vault',
            style: TextStyle(color: theme.danger),
          ),
          subtitle: const Text('Moves it to Deleted vaults'),
          onTap: () => deleteVault(context, vault),
        ),
      ],
    );
  }
}
