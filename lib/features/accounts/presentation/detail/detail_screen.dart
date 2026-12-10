import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/layout.dart';
import '../../../../shared/overlays.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../../shared/widgets/pages.dart';
import '../../../../vault/model/account.dart';
import '../rename_account.dart';
import 'account_actions_bar.dart';
import 'account_details_table.dart';
import 'code_panel.dart';

/// One account: its code, its actions, its settings and Delete.
class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.account, this.inPane = false});

  final Account account;

  /// Whether it shows beside the accounts, closed rather than popped.
  final bool inPane;

  @override
  Widget build(BuildContext context) {
    final shell = AppScope.shellOf(context);
    return BackPage(
      title: account.name,
      subtitle: account.issuer.isEmpty ? null : account.label,
      canGoBack: !inPane,
      actions: [
        IconSquareButton.action(
          AppActions.rename,
          onPressed: () => _rename(context),
        ),
        if (inPane)
          IconSquareButton(
            icon: AppIcon.close,
            tooltip: 'Close',
            onPressed: () => shell.selectAccount(null),
          ),
      ],
      child: ListView(
        children: [
          ResponsiveBody(
            maxWidth: 560,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                Center(
                  child: MonogramTile(
                    text: account.name,
                    color: account.color,
                    size: 56,
                  ),
                ),
                CodePanel(account: account),
                AccountActionsBar(account: account),
                const SectionLabel('Details'),
                AccountDetailsTable(account: account),
                const SizedBox(height: Space.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: context.theme.danger,
                    ),
                    icon: Icon(AppActions.delete.icon.data),
                    label: Text(AppActions.delete.label),
                    onPressed: () => _delete(context),
                  ),
                ),
                const SizedBox(height: Space.xl),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final app = AppScope.appOf(context);
    final renamed = await renameAccount(context, account);
    if (renamed == null || !context.mounted) return;
    await runAction(
      context,
      () => app.accountActions.edit(
        shownVaultId(context),
        account.id,
        issuer: renamed.issuer,
        label: renamed.label,
      ),
    );
  }

  /// Moves the account to the trash at once, with Undo.
  Future<void> _delete(BuildContext context) async {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final root = Navigator.of(context, rootNavigator: true).context;
    final vaultId = shell.vaultId;
    if (vaultId == null) return;
    final deleted = await runAction(
      context,
      () => app.accountActions.delete(vaultId, account.id),
    );
    if (!deleted) return;
    shell.selectAccount(null);
    if (!root.mounted) return;
    showSnack(
      root,
      '${account.name} moved to Trash',
      onAction: () => runAction(
        root,
        () => app.accountActions.restore(vaultId, account.id),
      ),
    );
  }
}
