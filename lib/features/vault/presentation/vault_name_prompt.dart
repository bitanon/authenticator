import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../../vault/model/vault.dart';
import '../../../vault/model/vault_name.dart';

/// Asks for the name of a new vault, creates it and shows it.
Future<void> newVault(BuildContext context) async {
  final app = AppScope.appOf(context);
  final shell = AppScope.shellOf(context);
  final id = await showAdaptive<String>(
    context,
    title: AppActions.newVault.label,
    message:
        'Keep a group of accounts apart, such as work or family. Your '
        'passphrase opens it with the rest.',
    builder: (context) => _NameForm(
      name: '',
      others: app.data.namesInUse(),
      action: 'Create vault',
      icon: AppIcon.add,
      onSubmit: app.vaultActions.create,
    ),
  );
  if (id != null) shell.selectVault(id);
}

/// Asks for a new name for [vault].
Future<void> renameVault(BuildContext context, VaultRecord vault) {
  final app = AppScope.appOf(context);
  return showAdaptive<void>(
    context,
    title: 'Rename ${vault.name}',
    builder: (context) => _NameForm(
      name: vault.name,
      others: app.data.namesInUse(except: vault.id),
      action: AppActions.rename.label,
      icon: AppActions.rename.icon,
      onSubmit: (name) => app.vaultActions.rename(vault.id, name),
    ),
  );
}

/// A vault name field and its button. Closes with what [onSubmit] returns.
class _NameForm<T> extends StatefulWidget {
  const _NameForm({
    required this.name,
    required this.others,
    required this.action,
    required this.icon,
    required this.onSubmit,
  });

  final String name;

  /// The names of the other vaults in use, which this one can't take.
  final List<String> others;
  final String action;
  final AppIcon icon;
  final Future<T> Function(String name) onSubmit;

  @override
  State<_NameForm<T>> createState() => _NameFormState<T>();
}

class _NameFormState<T> extends State<_NameForm<T>> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppForm(
    onSubmit: () async {
      final result = await widget.onSubmit(_name.text.trim());
      if (context.mounted) Navigator.pop(context, result);
    },
    child: Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          TextFormField(
            controller: _name,
            autofocus: true,
            maxLength: vaultNameMaxLength,
            // The limit holds without a running count under the field.
            decoration: const InputDecoration(
              labelText: 'Vault name',
              counterText: '',
            ),
            validator: (value) =>
                validateVaultName(value ?? '', existing: widget.others),
            onFieldSubmitted: (_) => AppForm.of(context).submit(),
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
