import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../unlock/data/secure_key_store.dart';
import '../../unlock/presentation/biometric_switch.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../../unlock/presentation/new_passphrase_fields.dart';

/// Asks for the open vault's passphrase, a new one and whether to unlock
/// with biometrics, then seals the vault again under the new one. Only the
/// passphrase opens this: no biometric check stands in for it. Afterwards
/// offers a fresh backup of every vault, since older ones still hold this
/// vault under the old passphrase,
/// and says when biometric unlock is off because its check didn't finish.
Future<void> changePassphrase(BuildContext context) async {
  final app = AppScope.appOf(context);
  // Whether biometric unlock was asked for, or null when nothing changed.
  final biometric = await showAdaptive<bool>(
    context,
    title: 'Change passphrase',
    message:
        'Backups you already made hold this vault under the current '
        'passphrase. Back up again after the change.',
    builder: (context) => _ChangeForm(biometric: app.biometricEnabled),
  );
  if (biometric == null || !context.mounted) return;
  showSnack(
    context,
    biometric && !app.biometricEnabled
        ? 'Passphrase changed. Biometric unlock is off because its check '
              "didn't finish."
        : 'Passphrase changed',
    action: 'Back up',
    onAction: () {
      if (context.mounted) backUpAllVaults(context);
    },
  );
}

class _ChangeForm extends StatefulWidget {
  const _ChangeForm({required this.biometric});

  /// Whether biometric unlock is on now, where the switch starts.
  final bool biometric;

  @override
  State<_ChangeForm> createState() => _ChangeFormState();
}

class _ChangeFormState extends State<_ChangeForm> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  late var _biometric = widget.biometric;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  /// With biometric unlock on, its check follows the change, so the
  /// keyboard closes first to give the check the screen.
  Future<void> _change() async {
    final biometric = _biometric && SecureKeyStore.supportsBiometricCache;
    if (biometric) FocusManager.instance.primaryFocus?.unfocus();
    await AppScope.appOf(context).vaultActions.changePassphrase(
      current: _current.text,
      next: _next.text,
      biometric: biometric,
    );
    if (mounted) Navigator.pop(context, biometric);
  }

  @override
  Widget build(BuildContext context) => AppForm(
    onSubmit: _change,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        // Done or Enter only closes the keyboard: the button is the only
        // way to change the passphrase, so a half-typed one never is.
        PassphraseField(
          controller: _current,
          label: 'Current passphrase',
          submitOnEnter: false,
        ),
        NewPassphraseFields(
          controller: _next,
          label: 'New passphrase',
          note: lostPassphraseNote,
        ),
        if (SecureKeyStore.supportsBiometricCache)
          BiometricSwitch(
            value: _biometric,
            onChanged: (on) => setState(() => _biometric = on),
          ),
        const FormErrorText(),
        const PromptButtons(
          primary: SubmitButton('Change passphrase', icon: AppIcon.passphrase),
        ),
      ],
    ),
  );
}
