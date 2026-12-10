import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/errors.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../data/secure_key_store.dart';
import 'biometric_option.dart';

/// A passphrase or password field that keeps other apps out: no password
/// manager or autofill, no keyboard suggestions or learning, and no copy or
/// cut, even while the text is shown. Pasting still works. Never put it in
/// an [AutofillGroup].
class PassphraseField extends StatefulWidget {
  const PassphraseField({
    super.key,
    required this.controller,
    this.label = 'Passphrase',
    this.autofocus = true,
    this.validator,
    this.submitOnEnter = true,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final FormFieldValidator<String>? validator;
  final bool submitOnEnter;

  @override
  State<PassphraseField> createState() => _PassphraseFieldState();
}

class _PassphraseFieldState extends State<PassphraseField> {
  var _visible = false;

  @override
  Widget build(BuildContext context) => Actions(
    // Ctrl+C and Ctrl+X do nothing here.
    actions: {CopySelectionTextIntent: DoNothingAction()},
    child: TextFormField(
      controller: widget.controller,
      autofocus: widget.autofocus,
      obscureText: !_visible,
      keyboardType: TextInputType.visiblePassword,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      // Null, unlike an empty list, keeps the field out of autofill and
      // password managers on every platform.
      autofillHints: null,
      contextMenuBuilder: _menuWithoutCopy,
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
      // Without a handler, Done or Enter closes the keyboard.
      onFieldSubmitted: widget.submitOnEnter
          ? (_) => AppForm.of(context).submit()
          : null,
    ),
  );
}

/// The field's menu without Copy and Cut.
Widget _menuWithoutCopy(BuildContext context, EditableTextState state) =>
    AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: [
        for (final item in state.contextMenuButtonItems)
          if (item.type != ContextMenuButtonType.copy &&
              item.type != ContextMenuButtonType.cut)
            item,
      ],
    );

/// Asks for a passphrase and passes it to [onSubmit]. A wrong one keeps the
/// prompt open with its error. Resolves true once [onSubmit] succeeds.
///
/// With [biometricVault], whose biometric unlock is on, the prompt also
/// offers Use biometrics, which runs [onBiometric] instead.
Future<bool> askPassphrase(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required Future<void> Function(String passphrase) onSubmit,
  String label = 'Passphrase',
  AppIcon icon = AppIcon.unlocked,
  String? biometricVault,
  Future<void> Function()? onBiometric,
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
      biometricVault: biometricVault,
      onBiometric: onBiometric,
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
    this.biometricVault,
    this.onBiometric,
  });

  final String label;
  final String action;
  final AppIcon icon;
  final Future<void> Function(String passphrase) onSubmit;
  final String? biometricVault;
  final Future<void> Function()? onBiometric;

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
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        PassphraseField(controller: _value, label: widget.label),
        if (widget.onBiometric case final onBiometric?)
          if (biometricsReady(context, widget.biometricVault))
            BiometricOption(
              onPassed: () async {
                await onBiometric();
                if (context.mounted) Navigator.pop(context, true);
              },
            ),
        const FormErrorText(),
        PromptButtons(
          primary: SubmitButton(widget.action, icon: widget.icon),
        ),
      ],
    ),
  );
}

/// Checks access before a sensitive action, such as showing a setup key:
/// within a minute of the last check, with biometrics, or with the
/// passphrase. The prompt's button is named after [action].
Future<bool> confirmVaultAccess(
  BuildContext context, {
  required String action,
}) async {
  final session = AppScope.appOf(context).session;
  final open = session.current;
  if (open == null) return false;
  var verified = false;
  await runAction(context, () async => verified = await session.verifyAccess());
  if (verified || !context.mounted) return verified && context.mounted;
  final confirmed = await askPassphrase(
    context,
    title: "Confirm it's you",
    message: 'Enter the passphrase of this vault to continue.',
    action: action,
    onSubmit: (passphrase) async {
      if (!identical(open, session.current)) throw AppError.sessionChanged;
      await session.confirmPassphrase(passphrase);
    },
    biometricVault: open.id,
    onBiometric: () async {
      if (!identical(open, session.current)) throw AppError.sessionChanged;
      if (!await session.verifyAccess()) throw AppError.biometricNotPassed;
    },
  );
  return confirmed && context.mounted;
}

/// Offers to cache the open vault's key behind biometric unlock. Saving it
/// asks for biometrics once.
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
      return consent && context.mounted;
    }),
  );
}
