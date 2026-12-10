import 'package:material_ui/material_ui.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../vault/domain/passphrase.dart';
import 'credential_prompt.dart';
import 'passphrase_feedback.dart';

/// The reminder under every new vault passphrase.
const String lostPassphraseNote =
    "Bitanon never stores your passphrase and can't recover it. "
    'Write it down and keep it somewhere safe.';

/// Choosing a passphrase or password: the field, a checklist of the rule
/// and, once typing starts, a strength meter that only advises. An optional
/// [note] follows. Show is the guard against a typo: there is no second
/// field to type it again. Done or Enter only closes the keyboard, so a
/// half-typed passphrase is never used: only the form's button submits.
class NewPassphraseFields extends StatefulWidget {
  const NewPassphraseFields({
    super.key,
    required this.controller,
    this.label = 'Passphrase',
    this.autofocus = false,
    this.note,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final String? note;

  @override
  State<NewPassphraseFields> createState() => _NewPassphraseFieldsState();
}

class _NewPassphraseFieldsState extends State<NewPassphraseFields> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.controller.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        PassphraseField(
          controller: widget.controller,
          label: widget.label,
          autofocus: widget.autofocus,
          submitOnEnter: false,
          validator: (value) =>
              meetsPassphraseRule(value ?? '') ? null : passphraseRule,
        ),
        PassphraseChecklist(value),
        if (value.isNotEmpty)
          PassphraseStrengthMeter(passphraseStrength(value)),
        if (widget.note case final note?) PassphraseNote(note),
      ],
    );
  }
}

/// Asks for a new password, such as a backup's, and passes it to
/// [onSubmit]. Resolves true once [onSubmit] succeeds.
Future<bool> askNewPassword(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required Future<void> Function(String password) onSubmit,
  String label = 'Password',
  AppIcon icon = AppIcon.backup,
}) async {
  final done = await showAdaptive<bool>(
    context,
    title: title,
    message: message,
    builder: (context) => _NewPasswordPrompt(
      label: label,
      action: action,
      icon: icon,
      onSubmit: onSubmit,
    ),
  );
  return done == true;
}

class _NewPasswordPrompt extends StatefulWidget {
  const _NewPasswordPrompt({
    required this.label,
    required this.action,
    required this.icon,
    required this.onSubmit,
  });

  final String label;
  final String action;
  final AppIcon icon;
  final Future<void> Function(String password) onSubmit;

  @override
  State<_NewPasswordPrompt> createState() => _NewPasswordPromptState();
}

class _NewPasswordPromptState extends State<_NewPasswordPrompt> {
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
        NewPassphraseFields(
          controller: _value,
          label: widget.label,
          autofocus: true,
        ),
        const FormErrorText(),
        PromptButtons(
          primary: SubmitButton(widget.action, icon: widget.icon),
        ),
      ],
    ),
  );
}
