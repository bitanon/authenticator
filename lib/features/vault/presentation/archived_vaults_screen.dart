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
                        'Archived vaults stay encrypted. Restore puts a vault '
                        'back in your list as it was, with the same '
                        'passphrase.',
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

  final VaultRecord vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final backedUp = vault.backedUpAt;
    final archivedAt = vault.archivedAt ?? app.now();
    final RestorableItem item = (
      name: vault.name,
      color: vaultColor(vault.id, vault.color),
      status: 'Archived ${relativeTime(context, archivedAt, app.now())}',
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
    return RestorableRow(
      item: item,
      onTap: () => showRestorableSheet(
        context,
        item: item,
        forgetWarning: vault.biometric
            ? 'The vault, all its accounts and its biometric unlock on this '
                  'device will be gone for good.'
            : 'The vault and all its accounts will be gone for good.',
        restore: () => app.vaultActions.restore(vault.id),
        deleteForever: () => app.vaultActions.deleteForever(vault.id),
      ),
    );
  }
}
