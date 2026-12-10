import 'package:material_ui/material_ui.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../../vault/model/account.dart';

/// Asks for a new service and account name for [account]. Resolves to the
/// renamed copy, or null when cancelled. Nothing is saved here.
Future<Account?> renameAccount(BuildContext context, Account account) =>
    showAdaptive<Account>(
      context,
      title: 'Rename ${account.name}',
      builder: (context) => _RenameForm(account),
    );

class _RenameForm extends StatefulWidget {
  const _RenameForm(this.account);

  final Account account;

  @override
  State<_RenameForm> createState() => _RenameFormState();
}

class _RenameFormState extends State<_RenameForm> {
  late final _issuer = TextEditingController(text: widget.account.issuer);
  late final _label = TextEditingController(text: widget.account.label);

  @override
  void dispose() {
    _issuer.dispose();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppForm(
    onSubmit: () async => Navigator.pop(
      context,
      widget.account.copyWith(
        issuer: _issuer.text.trim(),
        label: _label.text.trim(),
      ),
    ),
    child: Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          TextFormField(
            controller: _issuer,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Service'),
            validator: (_) => validateAccountName(_issuer.text, _label.text),
            onFieldSubmitted: (_) => AppForm.of(context).submit(),
          ),
          TextFormField(
            controller: _label,
            decoration: const InputDecoration(labelText: 'Account'),
            onFieldSubmitted: (_) => AppForm.of(context).submit(),
          ),
          const PromptButtons(
            primary: SubmitButton('Rename', icon: AppIcon.edit),
          ),
        ],
      ),
    ),
  );
}
