import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/layout.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/pages.dart';
import '../../backup/presentation/restore/restore_wizard.dart';
import '../../vault/domain/vault.dart';
import '../../vault/presentation/deleted_vaults_screen.dart';
import '../data/secure_key_store.dart';
import 'new_passphrase_fields.dart';

const createVaultPage = ShellPage('create-vault', _build);

Widget _build(BuildContext context) => const CreateVaultScreen();

/// Creates a vault: its name, its passphrase and biometric unlock. On first
/// run it opens with a short introduction and a way to restore instead.
class CreateVaultScreen extends StatefulWidget {
  const CreateVaultScreen({super.key, this.firstRun = false});

  final bool firstRun;

  @override
  State<CreateVaultScreen> createState() => _CreateVaultScreenState();
}

class _CreateVaultScreenState extends State<CreateVaultScreen> {
  late final _name = TextEditingController(
    text: AppScope.appOf(context).hasVaults ? '' : defaultVaultName,
  );
  final _passphrase = TextEditingController();
  var _biometric = false;

  @override
  void dispose() {
    _name.dispose();
    _passphrase.dispose();
    super.dispose();
  }

  /// Biometric unlock is a step after the vault exists, so its failure is
  /// reported without keeping the user on this form.
  Future<void> _create() async {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final root = Navigator.of(context, rootNavigator: true).context;
    await app.vaultActions.create(_name.text.trim(), _passphrase.text);
    var biometricFailed = false;
    if (_biometric &&
        await Biometric.instance.authenticate(
          reason: 'Turn on biometric unlock',
        )) {
      try {
        await app.vaultActions.setBiometric(true);
      } catch (_) {
        biometricFailed = true;
      }
    }
    shell.selectVault(app.openId);
    if (biometricFailed && root.mounted) {
      showSnack(
        root,
        "Biometric unlock couldn't be turned on. Try again in Settings.",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = AppForm(onSubmit: _create, child: _form());
    final body = ListView(
      children: [
        ResponsiveBody(
          maxWidth: 480,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.lg,
            children: [
              if (widget.firstRun) ...[
                const SizedBox(height: Space.lg),
                const _Intro(),
              ],
              form,
              const SizedBox(height: Space.xl),
            ],
          ),
        ),
      ],
    );
    if (widget.firstRun) return body;
    return BackPage(title: 'New vault', child: body);
  }

  Widget _form() => Builder(
    builder: (context) {
      final app = AppScope.appOf(context);
      return AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.md,
          children: [
            TextFormField(
              controller: _name,
              autofocus: !widget.firstRun,
              maxLength: vaultNameMaxLength,
              decoration: const InputDecoration(labelText: 'Vault name'),
              validator: (value) => validateVaultName(
                value ?? '',
                existing: [for (final vault in app.vaults) vault.name],
              ),
              onFieldSubmitted: (_) => AppForm.of(context).submit(),
            ),
            NewPassphraseFields(controller: _passphrase),
            if (SecureKeyStore.supportsBiometricCache)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _biometric,
                onChanged: (on) => setState(() => _biometric = on),
                title: const Text('Biometric unlock'),
                subtitle: const Text(
                  "Saves the vault's key in your device's secure storage, "
                  'released after a biometric check.',
                ),
              ),
            const FormErrorText(),
            const SubmitButton('Create vault', icon: AppIcon.lock),
          ],
        ),
      );
    },
  );
}

/// The first-run introduction, with Restore and Deleted vaults above it.
class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Row(
          spacing: Space.sm,
          children: [
            Icon(AppIcon.brand.data, color: theme.ring),
            Expanded(child: Text('Bitanon', style: theme.title)),
            TextButton.icon(
              icon: Icon(AppActions.restoreBackup.icon.data),
              label: Text(AppActions.restoreBackup.label),
              onPressed: () => shell.open(restorePage),
            ),
          ],
        ),
        if (app.deletedVaults.isNotEmpty) const DeletedVaultsTile(),
        Semantics(
          container: true,
          header: true,
          child: Text('Create your first vault', style: theme.display),
        ),
        for (final line in const [
          'A vault keeps the codes for your accounts, encrypted on this device.',
          'It opens with a passphrase you choose. Bitanon never stores it.',
          'Back up your vaults to a file so you can restore them anywhere.',
        ])
          Text(line, style: theme.body),
      ],
    );
  }
}
