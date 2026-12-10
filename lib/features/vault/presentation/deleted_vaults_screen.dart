import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/layout.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/pages.dart';
import '../domain/vault.dart';

const deletedVaultsPage = ShellPage('deleted-vaults', _build);

Widget _build(BuildContext context) => const DeletedVaultsScreen();

/// Vaults moved here by Delete, still encrypted, until they are restored
/// or deleted forever.
class DeletedVaultsScreen extends StatelessWidget {
  const DeletedVaultsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final vaults = app.deletedVaults;
    return BackPage(
      title: 'Deleted vaults',
      subtitle: 'Kept until you delete them forever',
      actions: [
        if (vaults.isNotEmpty)
          IconSquareButton(
            icon: AppIcon.emptyTrash,
            tooltip: 'Empty',
            color: context.theme.danger,
            onPressed: () => _empty(context, vaults.length),
          ),
      ],
      child: vaults.isEmpty
          ? const EmptyState(
              icon: AppIcon.trash,
              title: 'No deleted vaults',
              message:
                  'Vaults you delete wait here until you restore them or '
                  'delete them forever.',
            )
          : ListView(
              children: [
                ResponsiveBody(
                  child: Column(
                    spacing: Space.xs,
                    children: [
                      for (final vault in vaults) _DeletedVaultTile(vault),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _empty(BuildContext context, int count) async {
    final app = AppScope.appOf(context);
    final sure = await confirm(
      context,
      title: 'Empty Deleted vaults?',
      message:
          '${countLabel(count, 'vault')} and all their accounts will be gone '
          "for good. This can't be undone.",
      action: 'Empty',
      destructive: true,
    );
    if (sure && context.mounted) {
      await runAction(context, app.vaultActions.emptyDeleted);
    }
  }
}

class _DeletedVaultTile extends StatelessWidget {
  const _DeletedVaultTile(this.vault);

  final VaultRecord vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final deleted = vault.deletedAt ?? app.now();
    return ListTile(
      leading: MonogramTile(text: vault.name, color: vaultColor(vault.id)),
      title: Text(vault.name),
      subtitle: Text('Deleted ${relativeTime(context, deleted, app.now())}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '${AppActions.restore.label} ${vault.name}',
            icon: Icon(AppActions.restore.icon.data),
            onPressed: () => runAction(
              context,
              () => app.vaultActions.restore(vault.id),
              done: '${vault.name} restored',
            ),
          ),
          IconButton(
            tooltip: '${AppActions.deleteForever.label}: ${vault.name}',
            icon: Icon(AppActions.deleteForever.icon.data),
            onPressed: () => _deleteForever(context),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteForever(BuildContext context) async {
    final app = AppScope.appOf(context);
    final sure = await confirm(
      context,
      title: 'Delete ${vault.name} forever?',
      message:
          "The vault and all its accounts will be gone for good. This can't "
          'be undone.',
      action: AppActions.deleteForever.label,
      destructive: true,
    );
    if (sure && context.mounted) {
      await runAction(context, () => app.vaultActions.deleteForever(vault.id));
    }
  }
}

/// Opens Deleted vaults, with how many it holds.
class DeletedVaultsTile extends StatelessWidget {
  const DeletedVaultsTile({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return ListTile(
      leading: Icon(AppActions.deletedVaults.icon.data),
      title: Text(
        '${AppActions.deletedVaults.label} (${app.deletedVaults.length})',
      ),
      trailing: Icon(AppIcon.forward.data),
      onTap: () => AppScope.shellOf(context).open(deletedVaultsPage),
    );
  }
}
