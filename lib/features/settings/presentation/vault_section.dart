import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/actions.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../accounts/presentation/export_screen.dart';
import '../../unlock/data/secure_key_store.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../../vault/domain/vault.dart';
import '../../vault/presentation/trash_screen.dart';
import '../../vault/presentation/vault_list/vault_menu.dart';
import 'change_passphrase_form.dart';
import 'settings_screen.dart';
import 'vault_color.dart';

/// Settings for the open vault. Lock now and Back up sit on the summary
/// card above it.
class VaultSection extends StatelessWidget {
  const VaultSection({super.key, required this.vault});

  final VaultRecord vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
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
          () => renameVault(context, vault),
          value: vault.name,
        ),
        ListTile(
          leading: const SettingIcon(AppIcon.color),
          title: const Text('Color'),
          trailing: SettingTrailing(
            swatch: ColorDot(index: vaultColorIndex(vault.id, vault.color)),
          ),
          onTap: () => chooseVaultColor(context, vault),
        ),
        ListTile(
          leading: const SettingIcon(AppIcon.passphrase),
          title: const Text('Change passphrase'),
          trailing: const SettingTrailing(),
          onTap: () => changePassphrase(context),
        ),
        if (SecureKeyStore.supportsBiometricCache) _BiometricSwitch(vault),
        ListTile(
          leading: SettingIcon(AppActions.export.icon),
          title: const Text('Export accounts'),
          trailing: const SettingTrailing(),
          onTap: () async {
            if (app.accounts.isEmpty) {
              return showSnack(context, 'This vault has no accounts yet.');
            }
            if (await confirmVaultAccess(context, action: 'Export accounts')) {
              shell.open(exportPage(app.accounts));
            }
          },
        ),
        row(
          AppActions.trash,
          () => shell.open(trashPage),
          value: app.trash.isEmpty
              ? 'Empty'
              : countLabel(app.trash.length, 'account'),
        ),
        ListTile(
          leading: SettingIcon(AppActions.archiveVault.icon, plain: true),
          title: Text(AppActions.archiveVault.label),
          trailing: const SettingTrailing(),
          onTap: () => archiveVault(context, vault),
        ),
      ],
    );
  }
}

/// Biometric unlock for [vault]. Turning it off asks for the passphrase.
class _BiometricSwitch extends StatelessWidget {
  const _BiometricSwitch(this.vault);

  final VaultRecord vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return SwitchListTile(
      secondary: const SettingIcon(AppIcon.biometric),
      title: const Text('Biometric unlock'),
      value: app.biometricEnabled,
      onChanged: (on) => on
          ? offerBiometricUnlock(context, reportUnavailable: true)
          : askPassphrase(
              context,
              title: 'Turn off biometric unlock?',
              message:
                  'Enter the passphrase of ${vault.name} to turn it off. The '
                  'copy of its key is removed from this device.',
              action: 'Turn off',
              icon: AppIcon.biometric,
              onSubmit: app.vaultActions.disableBiometric,
            ),
    );
  }
}
