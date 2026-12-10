import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../unlock/presentation/biometric_option.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../../unlock/presentation/new_passphrase_fields.dart';

/// Asks for the open vault's passphrase and a new one, then seals the
/// vault again under the new one. When the new key can't be cached for
/// biometric unlock, says that biometric unlock is off.
Future<void> changePassphrase(BuildContext context) async {
  final app = AppScope.appOf(context);
  final hadBiometric = app.biometricEnabled;
  final changed = await showAdaptive<bool>(
    context,
    title: 'Change passphrase',
    message:
        'Your backups keep the passphrase they were made with. Back up '
        'again after the change.',
    builder: (context) => const _ChangeForm(),
  );
  if (changed == true && context.mounted) {
    showSnack(
      context,
      hadBiometric && !app.biometricEnabled
          ? 'Passphrase changed. Biometric unlock is off, so turn it on '
                'again to use it.'
          : 'Passphrase changed',
    );
  }
}

class _ChangeForm extends StatefulWidget {
  const _ChangeForm();

  @override
  State<_ChangeForm> createState() => _ChangeFormState();
}

class _ChangeFormState extends State<_ChangeForm> {
  final _current = TextEditingController();
  final _next = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  /// Changes it once [current] opens the vault, or with a null [current]
  /// once a biometric check passes.
  Future<void> _change(String? current) async {
    await AppScope.appOf(
      context,
    ).vaultActions.changePassphrase(current: current, next: _next.text);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AppForm(
    onSubmit: () => _change(_current.text),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        PassphraseField(controller: _current, label: 'Current passphrase'),
        if (biometricsReady(context, AppScope.appOf(context).openId))
          BiometricOption(
            label: 'Change with biometrics',
            onPassed: () => _change(null),
          ),
        NewPassphraseFields(controller: _next, label: 'New passphrase'),
        const FormErrorText(),
        const PromptButtons(
          primary: SubmitButton('Change', icon: AppIcon.passphrase),
        ),
      ],
    ),
  );
}
