import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../models/account.dart';
import '../../shared/actions.dart';
import '../../shared/app_icons.dart';
import '../../shared/layout.dart';
import '../../shared/overlays.dart';
import '../../shared/prompts/rename_account_prompt.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/account_details_table.dart';
import '../../shared/widgets/basics.dart';
import '../../shared/widgets/pages.dart';
import 'account_actions_bar.dart';
import 'code_panel.dart';

/// One account: its code, its actions, its settings and Archive.
class AccountDetailScreen extends StatelessWidget {
  const AccountDetailScreen({
    super.key,
    required this.account,
    this.inPane = false,
  });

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
                    icon: Icon(AppActions.archive.icon.data),
                    label: Text(AppActions.archive.label),
                    onPressed: () => _archive(context),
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

  /// Moves the account to Archived accounts at once, with Undo.
  Future<void> _archive(BuildContext context) async {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final root = Navigator.of(context, rootNavigator: true).context;
    final vaultId = shell.vaultId;
    if (vaultId == null) return;
    final archived = await runAction(
      context,
      () => app.accountActions.archive(vaultId, account.id),
    );
    if (!archived) return;
    shell.selectAccount(null);
    if (!root.mounted) return;
    showSnack(
      root,
      '${account.name} archived',
      onAction: () => runAction(
        root,
        () => app.accountActions.restore(vaultId, account.id),
      ),
    );
  }
}
