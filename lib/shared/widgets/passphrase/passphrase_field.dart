import 'package:material_ui/material_ui.dart';

import '../../app_icons.dart';
import '../../forms.dart';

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
