import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../shared/actions.dart';
import '../../shared/app_icons.dart';
import '../../shared/overlays.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/basics.dart';
import '../../shared/widgets/brand_bar.dart';
import '../../utils/format.dart';

/// The accounts header: the vault name, the lock button and Settings, with
/// the search field below.
class AccountsHeader extends StatelessWidget {
  const AccountsHeader({
    super.key,
    required this.switcher,
    required this.search,
    required this.onSearchSubmitted,
  });

  /// Whether the vault name opens the vault switcher.
  final bool switcher;
  final TextEditingController search;
  final VoidCallback onSearchSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final name = selectedVault(context)?.name ?? '';
    final title = Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.display,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Row(
            spacing: Space.sm,
            children: [
              Expanded(
                child: switcher
                    ? _VaultSwitcherButton(title)
                    : Semantics(
                        container: true,
                        header: true,
                        child: title,
                      ),
              ),
              const HeaderButtons(),
            ],
          ),
          _SearchField(search, onSearchSubmitted),
        ],
      ),
    );
  }
}

class _VaultSwitcherButton extends StatelessWidget {
  const _VaultSwitcherButton(this.title);

  final Widget title;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        iconAlignment: IconAlignment.end,
        icon: Icon(
          AppIcon.expand.data,
          color: theme.muted,
          opticalSize: 2,
        ),
        // No container: the name is the button's label.
        label: Semantics(
          header: true,
          hint: 'Switch vault',
          child: title,
        ),
        style: TextButton.styleFrom(
          foregroundColor: theme.text,
          padding: const EdgeInsets.all(8.0),
        ),
        onPressed: () => _switchVault(context),
      ),
    );
  }

  Future<void> _switchVault(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    return showAdaptive<void>(
      context,
      title: 'Switch vault',
      builder: (context) {
        void choose(String? id) {
          Navigator.pop(context);
          shell.selectVault(id);
        }

        return Column(
          spacing: Space.md,
          children: [
            for (final vault in app.vaults)
              ListTile(
                leading: MonogramTile(
                  text: vault.name,
                  color: vaultColor(vault.id, vault.record.color),
                  size: 36,
                ),
                title: Text(vault.name),
                subtitle: Text(
                  countLabel(vault.contents.accounts.length, 'account'),
                ),
                selected: vault.id == shell.vaultId,
                onTap: () => choose(vault.id),
              ),
            ListTile(
              leading: Icon(AppIcon.back.data),
              title: const Text('All vaults'),
              onTap: () => choose(null),
            ),
          ],
        );
      },
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField(this.search, this.onSubmitted);

  final TextEditingController search;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final shell = AppScope.shellOf(context);
    final theme = context.theme;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (search.text.isEmpty) {
            shell.searchFocus.unfocus();
          } else {
            search.clear();
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            FocusScope.of(context).focusInDirection(TraversalDirection.down),
      },
      child: ValueListenableBuilder(
        valueListenable: search,
        builder: (context, value, _) => TextField(
          controller: search,
          focusNode: shell.searchFocus,
          textInputAction: TextInputAction.search,
          // Typing is activity, which an on-screen keyboard doesn't report.
          onChanged: (_) => AppScope.appOf(context).session.autoLock.touch(),
          decoration: InputDecoration(
            // A label that never floats looks like a hint, and keeps the
            // field named for screen readers once it holds text.
            labelText: 'Search accounts',
            labelStyle: theme.body.copyWith(color: theme.dim),
            floatingLabelBehavior: FloatingLabelBehavior.never,
            prefixIcon: Icon(AppIcon.search.data),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: Icon(AppIcon.clear.data),
                    onPressed: search.clear,
                  ),
            suffixText: value.text.isEmpty ? AppActions.search.keys : null,
          ),
          onSubmitted: (_) => onSubmitted(),
        ),
      ),
    );
  }
}
