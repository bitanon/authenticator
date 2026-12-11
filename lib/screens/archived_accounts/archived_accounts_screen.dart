import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../models/app_error.dart';
import '../../models/vault_data.dart';
import '../../shared/actions.dart';
import '../../shared/app_icons.dart';
import '../../shared/layout.dart';
import '../../shared/overlays.dart';
import '../../shared/prompts/restorable_sheet.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/account_details_table.dart';
import '../../shared/widgets/basics.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/pages.dart';
import '../../utils/format.dart';

/// The archived accounts of the vault on screen, kept until they are
/// restored or deleted forever.
class ArchivedAccountsScreen extends StatelessWidget {
  const ArchivedAccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vault = selectedVault(context);
    final archived = vault?.contents.archived ?? const [];
    return BackPage(
      title: AppActions.archivedAccounts.label,
      subtitle: vault?.name,
      actions: [
        if (archived.isNotEmpty)
          IconSquareButton.action(
            AppActions.deleteAllForever,
            color: context.theme.danger,
            onPressed: () => _deleteAll(context, archived.length),
          ),
      ],
      child: archived.isEmpty
          ? const EmptyState(
              icon: AppIcon.archived,
              title: 'No archived accounts',
              message:
                  'Accounts you archive wait here until you restore them or '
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
                        'Archived accounts stay encrypted in this vault and '
                        'in its backups. Restore puts an account back in its '
                        'list.',
                        style: context.theme.caption,
                      ),
                      for (final item in archived)
                        _ArchivedRow(item, vault: vault!),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _deleteAll(BuildContext context, int count) async {
    final app = AppScope.appOf(context);
    final sure = await confirm(
      context,
      title: 'Delete all forever?',
      message:
          "${countLabel(count, 'account')} will be gone for good. This can't "
          'be undone.',
      action: AppActions.deleteAllForever.label,
      destructive: true,
    );
    if (sure && context.mounted) {
      await runAction(
        context,
        () => app.accountActions.deleteAllForever(shownVaultId(context)),
      );
    }
  }
}

class _ArchivedRow extends StatelessWidget {
  const _ArchivedRow(this.archived, {required this.vault});

  final ArchivedAccount archived;

  /// The vault whose Archived accounts holds [archived].
  final Vault vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final account = archived.account;
    final name = account.issuer.isEmpty ? account.label : account.issuer;
    final vaultId = vault.id;
    final RestorableItem item = (
      name: name,
      color: account.color,
      status:
          'Archived ${relativeTime(context, archived.archivedAt, app.now())}',
      facts: [
        if (account.issuer.isNotEmpty && account.label.isNotEmpty)
          ('Account', account.label),
        ('Type', otpKindLabel(account.kind)),
      ],
      restoreNote: 'Restore puts $name back in ${vault.name}.',
    );
    return RestorableRow(
      item: item,
      onTap: () => showRestorableSheet(
        context,
        item: item,
        forgetWarning: 'The account and its setup key will be gone for good.',
        restore: () async {
          final back = await app.accountActions.restore(vaultId, account.id);
          if (!back) throw AppError.duplicate;
          return item.name;
        },
        deleteForever: () =>
            app.accountActions.deleteForever(vaultId, account.id),
      ),
    );
  }
}
