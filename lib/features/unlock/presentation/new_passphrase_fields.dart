import 'package:material_ui/material_ui.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../vault/domain/passphrase.dart';
import 'credential_prompt.dart';

/// Choosing a passphrase or password: the field with its rule and a
/// strength meter, and a field to type it again. The meter only advises.
class NewPassphraseFields extends StatefulWidget {
  const NewPassphraseFields({
    super.key,
    required this.controller,
    this.label = 'Passphrase',
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;

  @override
  State<NewPassphraseFields> createState() => _NewPassphraseFieldsState();
}

class _NewPassphraseFieldsState extends State<NewPassphraseFields> {
  final _again = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _again.dispose();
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
          newPassword: true,
          validator: (value) =>
              meetsPassphraseRule(value ?? '') ? null : passphraseRule,
        ),
        if (value.isEmpty)
          Text(passphraseRule, style: context.theme.caption)
        else
          _StrengthMeter(passphraseStrength(value)),
        PassphraseField(
          controller: _again,
          label: 'Type it again',
          autofocus: false,
          newPassword: true,
          validator: (again) =>
              again == widget.controller.text ? null : "These don't match",
        ),
      ],
    );
  }
}

class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter(this.strength);

  final PassphraseStrength strength;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final (lit, color, text) = switch (strength) {
      PassphraseStrength.weak => (
        1,
        theme.danger,
        'Weak. Add a few more words to make it harder to guess.',
      ),
      PassphraseStrength.fair => (2, theme.ring, 'Fair. Longer is stronger.'),
      PassphraseStrength.strong => (3, theme.success, 'Strong.'),
    };
    return Semantics(
      liveRegion: true,
      label: 'Strength: $text',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.xs,
        children: [
          Row(
            spacing: Space.xs,
            children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Container(
                    height: Space.xs,
                    decoration: BoxDecoration(
                      color: i < lit ? color : theme.tick,
                      borderRadius: BorderRadius.circular(Radii.pill),
                    ),
                  ),
                ),
            ],
          ),
          Text(text, style: theme.caption),
        ],
      ),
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
    child: AutofillGroup(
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
    ),
  );
}
