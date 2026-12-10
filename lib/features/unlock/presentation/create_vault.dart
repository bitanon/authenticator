import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/layout.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/pages.dart';
import '../../vault/domain/vault.dart';
import '../data/secure_key_store.dart';
import 'first_run.dart';
import 'new_passphrase_fields.dart';

const createVaultPage = ShellPage('create-vault', _build);

Widget _build(BuildContext context) => const CreateVaultScreen();

/// Creates a vault: its name, its passphrase and biometric unlock. On first
/// run the form sits in [FirstRun], with a way to restore instead.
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

  /// With biometric unlock on, the vault is created only once its biometric
  /// check passes. Otherwise the form stays, with the error.
  Future<void> _create() async {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    // Enter leaves the keyboard up; closing it gives the check the screen.
    if (_biometric) FocusManager.instance.primaryFocus?.unfocus();
    await app.vaultActions.create(
      _name.text.trim(),
      _passphrase.text,
      biometric: _biometric,
    );
    shell.selectVault(app.openId);
  }

  Future<void> _setBiometric(bool on) async {
    if (on && !await Biometric.instance.isAvailable()) {
      if (mounted) {
        showSnack(context, 'Biometric unlock is unavailable on this device.');
      }
      return;
    }
    if (mounted) setState(() => _biometric = on);
  }

  @override
  Widget build(BuildContext context) {
    final form = AppForm(onSubmit: _create, child: _form());
    if (widget.firstRun) return FirstRun(form: form);
    return BackPage(
      title: 'New vault',
      child: ListView(
        padding: const EdgeInsets.only(bottom: Space.xl),
        children: [ResponsiveBody(maxWidth: 480, child: form)],
      ),
    );
  }

  Widget _form() => Builder(
    builder: (context) {
      final app = AppScope.appOf(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          TextFormField(
            controller: _name,
            autofocus: !widget.firstRun,
            maxLength: vaultNameMaxLength,
            // The limit holds without a running count under the field.
            decoration: const InputDecoration(
              labelText: 'Vault name',
              counterText: '',
            ),
            validator: (value) => validateVaultName(
              value ?? '',
              existing: [for (final vault in app.vaults) vault.name],
            ),
          ),
          NewPassphraseFields(
            controller: _passphrase,
            submitOnEnter: false,
            note:
                "Bitanon never stores your passphrase and can't recover it. "
                'Write it down and keep it somewhere safe.',
          ),
          if (SecureKeyStore.supportsBiometricCache)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _biometric,
              onChanged: _setBiometric,
              secondary: Icon(AppIcon.biometric.data),
              title: const Text('Unlock with biometrics'),
              subtitle: const Text(
                'Open this vault with your fingerprint or face. Its key '
                "stays in your device's secure storage.",
              ),
            ),
          const FormErrorText(),
          const SubmitButton('Create vault', icon: AppIcon.lock),
        ],
      );
    },
  );
}
