import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/actions.dart';
import '../../../../shared/overlays.dart';
import '../../../../vault/model/vault.dart';
import '../vault_name_prompt.dart';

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
