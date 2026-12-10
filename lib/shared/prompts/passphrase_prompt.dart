import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../app_icons.dart';
import '../forms.dart';
import '../overlays.dart';
import '../theme/tokens.dart';
import '../widgets/passphrase/biometric_option.dart';
import '../widgets/passphrase/passphrase_field.dart';

/// Asks for a passphrase and passes it to [onSubmit]. A wrong one keeps the
/// prompt open with its error. Resolves true once [onSubmit] succeeds.
///
/// While biometric unlock is on, [onBiometric] adds Use biometrics, which
/// runs it instead.
Future<bool> askPassphrase(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required Future<void> Function(String passphrase) onSubmit,
  String label = 'Passphrase',
  AppIcon icon = AppIcon.unlocked,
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
    this.onBiometric,
  });

  final String label;
  final String action;
  final AppIcon icon;
  final Future<void> Function(String passphrase) onSubmit;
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
          if (AppScope.appOf(context).biometricReady)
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
Future<bool> confirmAccess(
  BuildContext context, {
  required String action,
}) async {
  final check = AppScope.appOf(context).checkAccess();
  if (check == null) return false;
  var verified = false;
  await runAction(context, () async => verified = await check.quick());
  if (verified || !context.mounted) return verified && context.mounted;
  final confirmed = await askPassphrase(
    context,
    title: "Confirm it's you",
    message: 'Enter your passphrase to continue.',
    action: action,
    onSubmit: check.passphrase,
    onBiometric: check.biometrics,
  );
  return confirmed && context.mounted;
}
