import 'package:material_ui/material_ui.dart';

import '../../logic/import/qr_content.dart';
import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../actions.dart';
import '../app_icons.dart';
import '../forms.dart';
import '../overlays.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Asks for setup links, one to a line, and opens the review list with
/// their accounts.
Future<void> pasteSetupLinks(BuildContext context) async {
  final shell = AppScope.shellOf(context);
  final links = await showAdaptive<SetupLinks>(
    context,
    title: AppActions.pasteLink.label,
    builder: (context) => const _PasteForm(),
  );
  if (links == null) return;
  shell.open(
    AppPage.review(
      links.accounts,
      source: 'From a setup link',
      skipped: links.skipped,
      notice: links.total > 1 && links.parts < links.total
          ? 'You pasted ${links.parts} of the ${links.total} parts of this '
                'export. Add the others after adding these.'
          : null,
    ),
  );
}

class _PasteForm extends StatefulWidget {
  const _PasteForm();

  @override
  State<_PasteForm> createState() => _PasteFormState();
}

class _PasteFormState extends State<_PasteForm> {
  final _links = TextEditingController();

  @override
  void dispose() {
    _links.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppForm(
    // Throws an AppError, which the form shows, when nothing can be added.
    onSubmit: () async => Navigator.pop(context, readSetupLinks(_links.text)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Text(
          'Paste the setup link a website or another authenticator gives '
          'you, or a Google Authenticator export link. Put each link on its '
          'own line.',
          style: context.theme.body,
        ),
        // Links hold setup keys, so the keyboard learns and suggests nothing.
        TextFormField(
          controller: _links,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          keyboardType: TextInputType.multiline,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          style: context.theme.mono(14),
          decoration: const InputDecoration(
            labelText: 'Setup links',
            hintText: 'otpauth://totp/...',
          ),
        ),
        const FormErrorText(),
        const PromptButtons(
          primary: SubmitButton('Review accounts', icon: AppIcon.forward),
        ),
      ],
    ),
  );
}
