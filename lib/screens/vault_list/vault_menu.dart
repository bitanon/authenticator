import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/vault_record.dart';
import '../../shared/actions.dart';
import '../../shared/prompts/archive_vault.dart';
import '../../shared/prompts/vault_name_prompt.dart';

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
