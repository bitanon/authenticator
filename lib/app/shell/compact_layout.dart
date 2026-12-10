import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../logic/state/shell_state.dart';
import '../../screens/account_detail/account_detail_screen.dart';
import '../../screens/accounts/accounts_screen.dart';
import '../../screens/vault_list/vault_list_screen.dart';
import '../../shared/theme/tokens.dart';
import 'shell.dart';
import 'shell_pages.dart';

/// Phones and narrow windows: one page at a time. The vault list is the
/// root, then the vault, then the account, then any open pages.
class CompactLayout extends StatelessWidget {
  const CompactLayout({super.key, required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) {
    final shell = AppScope.shellOf(context);
    final vault = selectedVault(context);
    final account = selectedAccount(context);
    final glow = vault == null
        ? null
        : vaultColor(vault.id, vault.record.color);
    return ShellNavigator(
      navigatorKey: navigatorKey,
      pages: [
        shellPage(ShellState.rootPage, const VaultListScreen()),
        if (vault != null)
          shellPage(
            ShellState.vaultPage,
            glow: glow,
            AccountsScreen(key: ValueKey(vault.id)),
            floatingActionButton: addAccountButton(context),
          ),
        if (account != null)
          shellPage(
            ShellState.detailPage,
            AccountDetailScreen(key: ValueKey(account.id), account: account),
            glow: glow,
          ),
        ...openPages(shell, glow: glow),
      ],
    );
  }
}
