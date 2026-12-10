import 'package:material_ui/material_ui.dart';

import '../../../shared/theme/tokens.dart';
import '../../../vault/model/passphrase.dart';
import 'credential_prompt.dart';
import 'passphrase_feedback.dart';

/// The reminder under every new passphrase.
const String _lostPassphraseNote =
    "Bitanon never stores your passphrase and can't recover it. "
    'Write it down and keep it somewhere safe.';

/// Choosing a passphrase: the field, a checklist of the rule
/// and, once typing starts, a strength meter that only advises, then a
/// reminder that a lost passphrase can't be recovered. Show is the guard against a typo: there is no second
/// field to type it again. Done or Enter only closes the keyboard, so a
/// half-typed passphrase is never used: only the form's button submits.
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
        const PassphraseNote(_lostPassphraseNote),
      ],
    );
  }
}
