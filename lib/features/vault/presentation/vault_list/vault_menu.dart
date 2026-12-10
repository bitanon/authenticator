import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/actions.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/forms.dart';
import '../../../../shared/overlays.dart';
import '../../../../shared/theme/tokens.dart';
import '../../domain/vault.dart';
import '../../domain/vault_name.dart';

/// Gives a vault card its Rename and Archive vault menu, also offered to screen
/// readers as actions. The card reads as one button.
class VaultMenu extends StatefulWidget {
  const VaultMenu({super.key, required this.vault, required this.builder});

  final VaultRecord vault;

  /// Builds the card. Call `openMenu` to open the menu, at a point inside
  /// the card or below it.
  final Widget Function(
    BuildContext context,
    void Function([Offset? at]) openMenu,
  )
  builder;

  @override
  State<VaultMenu> createState() => _VaultMenuState();
}

class _VaultMenuState extends State<VaultMenu> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final vault = widget.vault;
    void rename() => renameVault(context, vault);
    void archive() => archiveVault(context, vault);
    return MergeSemantics(
      child: Semantics(
        button: true,
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Rename'): rename,
          CustomSemanticsAction(label: AppActions.archiveVault.label): archive,
        },
        child: MenuAnchor(
          controller: _menu,
          menuChildren: [
            actionMenuItem(AppActions.rename, rename),
            actionMenuItem(AppActions.archiveVault, archive),
          ],
          child: widget.builder(context, ([at]) => _menu.open(position: at)),
        ),
      ),
    );
  }
}

/// Asks for a new name for [vault].
Future<void> renameVault(BuildContext context, VaultRecord vault) async {
  final app = AppScope.appOf(context);
  final others = [
    for (final other in app.vaults)
      if (other.id != vault.id) other.name,
  ];
  await showAdaptive<void>(
    context,
    title: 'Rename ${vault.name}',
    builder: (context) => _RenameForm(
      name: vault.name,
      others: others,
      onSubmit: (name) => app.vaultActions.rename(vault.id, name),
    ),
  );
}

class _RenameForm extends StatefulWidget {
  const _RenameForm({
    required this.name,
    required this.others,
    required this.onSubmit,
  });

  final String name;
  final List<String> others;
  final Future<void> Function(String name) onSubmit;

  @override
  State<_RenameForm> createState() => _RenameFormState();
}

class _RenameFormState extends State<_RenameForm> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppForm(
    onSubmit: () async {
      await widget.onSubmit(_name.text.trim());
      if (context.mounted) Navigator.pop(context);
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
            decoration: const InputDecoration(labelText: 'Vault name'),
            validator: (value) =>
                validateVaultName(value ?? '', existing: widget.others),
            onFieldSubmitted: (_) => AppForm.of(context).submit(),
          ),
          const FormErrorText(),
          const PromptButtons(
            primary: SubmitButton('Rename', icon: AppIcon.edit),
          ),
        ],
      ),
    ),
  );
}

/// Moves [vault] to Archived vaults once confirmed, and offers Undo.
Future<void> archiveVault(BuildContext context, VaultRecord vault) async {
  final app = AppScope.appOf(context);
  final root = Navigator.of(context, rootNavigator: true).context;
  final confirmed = await confirm(
    context,
    title: 'Archive ${vault.name}?',
    message:
        'It moves to Archived vaults with all its accounts, still encrypted, '
        'until you restore it or delete it forever. Archived vaults is in '
        'Settings.',
    action: AppActions.archiveVault.label,
  );
  if (!confirmed || !root.mounted) return;
  final archived = await runAction(
    root,
    () => app.vaultActions.archive(vault.id),
  );
  if (!archived || !root.mounted) return;
  showSnack(
    root,
    '${vault.name} archived',
    onAction: () => runAction(root, () => app.vaultActions.restore(vault.id)),
  );
}
