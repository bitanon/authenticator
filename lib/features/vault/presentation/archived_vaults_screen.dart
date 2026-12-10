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
import '../../../vault/model/vault_data.dart';
import 'restorable_sheet.dart';

const archivedVaultsPage = ShellPage('archived-vaults', _build);

Widget _build(BuildContext context) => const ArchivedVaultsScreen();

/// Vaults moved here by Archive vault, still encrypted, until they are
/// restored or deleted forever, one at a time. Opened from Settings.
class ArchivedVaultsScreen extends StatelessWidget {
  const ArchivedVaultsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vaults = AppScope.appOf(context).archivedVaults;
    return BackPage(
      title: 'Archived vaults',
      subtitle: 'Kept until you delete them forever',
      child: vaults.isEmpty
          ? const EmptyState(
              icon: AppIcon.archived,
              title: 'No archived vaults',
              message:
                  'Vaults you archive wait here until you restore them or '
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
                        'Archived vaults stay encrypted, and backups keep '
                        'them. Restore puts a vault back in your list as it '
                        'was.',
                        style: context.theme.caption,
                      ),
                      for (final vault in vaults) _ArchivedVaultRow(vault),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _ArchivedVaultRow extends StatelessWidget {
  const _ArchivedVaultRow(this.vault);

  final Vault vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final record = vault.record;
    final archivedAt = record.archivedAt ?? app.now();
    final RestorableItem item = (
      name: vault.name,
      color: vaultColor(vault.id, record.color),
      status: 'Archived ${relativeTime(context, archivedAt, app.now())}',
      facts: [
        ('Created', shortDate(context, record.createdAt)),
        ('Accounts', '${vault.contents.accounts.length}'),
      ],
      restoreNote: 'Restore puts ${vault.name} back in your vault list.',
    );
    return RestorableRow(
      item: item,
      onTap: () => showRestorableSheet(
        context,
        item: item,
        forgetWarning: 'The vault and all its accounts will be gone for good.',
        restore: () => app.vaultActions.restore(vault.id),
        deleteForever: () => app.vaultActions.deleteForever(vault.id),
      ),
    );
  }
}
