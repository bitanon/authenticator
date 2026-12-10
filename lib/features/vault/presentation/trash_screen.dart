import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/errors.dart';
import '../../../shared/format.dart';
import '../../../shared/layout.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/pages.dart';
import '../../../vault/model/vault_data.dart';
import '../../accounts/presentation/detail/account_details_table.dart';
import 'restorable_sheet.dart';

const trashPage = ShellPage('trash', _build, ofVault: true);

Widget _build(BuildContext context) => const TrashScreen();

/// The deleted accounts of the vault on screen, kept until they are
/// restored or deleted forever.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vault = selectedVault(context);
    final trash = vault?.contents.trash ?? const [];
    return BackPage(
      title: 'Trash',
      subtitle: vault?.name,
      actions: [
        if (trash.isNotEmpty)
          IconSquareButton.action(
            AppActions.emptyTrash,
            color: context.theme.danger,
            onPressed: () => _empty(context, trash.length),
          ),
      ],
      child: trash.isEmpty
          ? const EmptyState(
              icon: AppIcon.trash,
              title: 'Trash is empty',
              message:
                  'Accounts you delete wait here until you restore them or '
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
                        'Deleted accounts stay encrypted in this vault. '
                        'Restore puts an account back in its list.',
                        style: context.theme.caption,
                      ),
                      for (final item in trash) _TrashRow(item, vault: vault!),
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
      title: 'Empty trash?',
      message:
          "${countLabel(count, 'account')} will be gone for good. This can't "
          'be undone.',
      action: AppActions.emptyTrash.label,
      destructive: true,
    );
    if (sure && context.mounted) {
      await runAction(
        context,
        () => app.accountActions.emptyTrash(shownVaultId(context)),
      );
    }
  }
}

class _TrashRow extends StatelessWidget {
  const _TrashRow(this.trashed, {required this.vault});

  final TrashedAccount trashed;

  /// The vault whose trash holds [trashed].
  final Vault vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final account = trashed.account;
    final name = account.issuer.isEmpty ? account.label : account.issuer;
    final vaultId = vault.id;
    final RestorableItem item = (
      name: name,
      color: account.color,
      status: 'Deleted ${relativeTime(context, trashed.deletedAt, app.now())}',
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
        },
        deleteForever: () =>
            app.accountActions.deleteForever(vaultId, account.id),
      ),
    );
  }
}
