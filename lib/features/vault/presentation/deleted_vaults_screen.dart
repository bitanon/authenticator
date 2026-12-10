import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/layout.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/pages.dart';
import '../domain/vault.dart';
import 'trashed_sheet.dart';

const deletedVaultsPage = ShellPage('deleted-vaults', _build);

Widget _build(BuildContext context) => const DeletedVaultsScreen();

/// Vaults moved here by Delete, still encrypted, until they are restored
/// or deleted forever, one at a time. Opened from Settings.
class DeletedVaultsScreen extends StatelessWidget {
  const DeletedVaultsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vaults = AppScope.appOf(context).deletedVaults;
    return BackPage(
      title: 'Deleted vaults',
      subtitle: 'Kept until you delete them forever',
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.md,
                    children: [
                      Text(
                        'Deleted vaults stay encrypted. Restore puts a vault '
                        'back in your list with the same passphrase.',
                        style: context.theme.caption,
                      ),
                      for (final vault in vaults) _DeletedVaultRow(vault),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _DeletedVaultRow extends StatelessWidget {
  const _DeletedVaultRow(this.vault);

  final VaultRecord vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final backedUp = vault.backedUpAt;
    final TrashedItem item = (
      name: vault.name,
      color: vaultColor(vault.id),
      deletedAt: vault.deletedAt ?? app.now(),
      facts: [
        ('Created', shortDate(context, vault.createdAt)),
        (
          'Last backup',
          backedUp == null
              ? 'Never'
              : relativeTime(context, backedUp, app.now()),
        ),
      ],
      restoreNote:
          'Restore puts ${vault.name} back in your vault list. It opens with '
          'the same passphrase.',
    );
    return TrashedRow(
      item: item,
      onTap: () => showTrashedSheet(
        context,
        item: item,
        forgetWarning: 'The vault and all its accounts will be gone for good.',
        restore: () => app.vaultActions.restore(vault.id),
        deleteForever: () => app.vaultActions.deleteForever(vault.id),
      ),
    );
  }
}
