import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/errors.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../data/secure_key_store.dart';

/// A passphrase or password field with password-manager hints, no
/// autocorrect and a button to show what was typed.
class PassphraseField extends StatefulWidget {
  const PassphraseField({
    super.key,
    required this.controller,
    this.label = 'Passphrase',
    this.autofocus = true,
    this.validator,
    this.newPassword = false,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final FormFieldValidator<String>? validator;

  /// Whether this sets a new passphrase, for password managers.
  final bool newPassword;

  @override
  State<PassphraseField> createState() => _PassphraseFieldState();
}

class _PassphraseFieldState extends State<PassphraseField> {
  var _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    autofocus: widget.autofocus,
    obscureText: !_visible,
    autocorrect: false,
    enableSuggestions: false,
    autofillHints: [
      widget.newPassword ? AutofillHints.newPassword : AutofillHints.password,
    ],
    decoration: InputDecoration(
      labelText: widget.label,
      suffixIcon: IconButton(
        tooltip: _visible ? 'Hide' : 'Show',
        icon: Icon((_visible ? AppIcon.hide : AppIcon.reveal).data),
        onPressed: () => setState(() => _visible = !_visible),
      ),
    ),
    validator:
        widget.validator ??
        (value) => (value ?? '').isEmpty
            ? 'Enter the ${widget.label.toLowerCase()}'
            : null,
    onFieldSubmitted: (_) => AppForm.of(context).submit(),
  );
}

/// Asks for a passphrase and passes it to [onSubmit]. A wrong one keeps the
/// prompt open with its error. Resolves true once [onSubmit] succeeds.
Future<bool> askPassphrase(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required Future<void> Function(String passphrase) onSubmit,
  String label = 'Passphrase',
  AppIcon icon = AppIcon.unlocked,
}) async {
  final done = await showAdaptive<bool>(
    context,
    title: title,
    message: message,
    builder: (context) => _PassphrasePrompt(
      label: label,
      action: action,
      icon: icon,
      onSubmit: onSubmit,
    ),
  );
  return done == true;
}

class _PassphrasePrompt extends StatefulWidget {
  const _PassphrasePrompt({
    required this.label,
    required this.action,
    required this.icon,
    required this.onSubmit,
  });

  final String label;
  final String action;
  final AppIcon icon;
  final Future<void> Function(String passphrase) onSubmit;

  @override
  State<_PassphrasePrompt> createState() => _PassphrasePromptState();
}

class _PassphrasePromptState extends State<_PassphrasePrompt> {
  final _value = TextEditingController();

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppForm(
    onSubmit: () async {
      await widget.onSubmit(_value.text);
      if (context.mounted) Navigator.pop(context, true);
    },
    child: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          PassphraseField(controller: _value, label: widget.label),
          const FormErrorText(),
          PromptButtons(
            primary: SubmitButton(widget.action, icon: widget.icon),
          ),
        ],
      ),
    ),
  );
}

/// Checks access before a sensitive action, such as revealing a setup key:
/// within a minute of the last check, with biometrics, or with the
/// passphrase.
Future<bool> confirmVaultAccess(BuildContext context) async {
  final session = AppScope.appOf(context).session;
  final open = session.current;
  if (open == null) return false;
  var verified = false;
  await runAction(context, () async => verified = await session.verifyAccess());
  if (verified || !context.mounted) return verified && context.mounted;
  final confirmed = await askPassphrase(
    context,
    title: 'Confirm it is you',
    message: 'Enter the passphrase of this vault to continue.',
    action: 'Continue',
    onSubmit: (passphrase) async {
      if (!identical(open, session.current)) throw AppError.sessionChanged;
      await session.confirmPassphrase(passphrase);
    },
  );
  return confirmed && context.mounted;
}

/// Offers to cache the open vault's key behind biometric unlock.
Future<void> offerBiometricUnlock(
  BuildContext context, {
  bool reportUnavailable = false,
}) async {
  final app = AppScope.appOf(context);
  await runAction(
    context,
    () => app.vaultActions.enrollBiometric(() async {
      final available =
          SecureKeyStore.supportsBiometricCache &&
          await Biometric.instance.isAvailable();
      if (!context.mounted) return false;
      if (!available) {
        if (reportUnavailable) {
          showSnack(context, 'Biometric unlock is unavailable on this device.');
        }
        return false;
      }
      final consent = await confirm(
        context,
        title: 'Turn on biometric unlock?',
        message:
            "Bitanon saves a copy of this vault's key in your device's "
            'secure storage, such as the Keychain, released only after a '
            'biometric check. Your passphrase is never stored. Turning it '
            'off in Settings removes the copy.',
        action: 'Turn on',
      );
      return consent &&
          context.mounted &&
          await Biometric.instance.authenticate(
            reason: 'Turn on biometric unlock',
          );
    }),
  );
}
