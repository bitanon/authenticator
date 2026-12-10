import 'package:material_ui/material_ui.dart';

import '../../features/accounts/presentation/detail/detail_screen.dart';
import '../../features/vault/presentation/accounts/vault_screen.dart';
import '../../features/vault/presentation/vault_list/vaults_screen.dart';
import '../../shared/theme/tokens.dart';
import '../app_scope.dart';
import 'shell.dart';
import 'shell_state.dart';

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
        shellPage(ShellState.rootPage, const VaultsScreen()),
        if (vault != null)
          shellPage(
            ShellState.vaultPage,
            glow: glow,
            VaultScreen(key: ValueKey(vault.id)),
            floatingActionButton: addAccountButton(context),
          ),
        if (account != null)
          shellPage(
            ShellState.detailPage,
            DetailScreen(key: ValueKey(account.id), account: account),
            glow: glow,
          ),
        ...openPages(shell, glow: glow),
      ],
    );
  }
}
