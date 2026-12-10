import 'package:material_ui/material_ui.dart';

import '../../features/accounts/presentation/detail/detail_screen.dart';
import '../../features/unlock/presentation/create_vault.dart';
import '../../features/unlock/presentation/unlock_screen.dart';
import '../../features/vault/presentation/accounts/vault_screen.dart';
import '../../features/vault/presentation/vault_list/vaults_screen.dart';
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
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final vault = selectedVault(context);
    final account = selectedAccount(context);
    return ShellNavigator(
      navigatorKey: navigatorKey,
      pages: [
        shellPage(
          ShellState.rootPage,
          app.hasVaults
              ? const VaultsScreen()
              : const CreateVaultScreen(firstRun: true),
        ),
        if (vault != null)
          shellPage(
            ShellState.vaultPage,
            vault.id == app.openId
                ? const VaultScreen()
                : UnlockScreen(key: ValueKey(vault.id), vault: vault),
            floatingActionButton: vault.id == app.openId
                ? addAccountButton(context)
                : null,
          ),
        if (account != null)
          shellPage(
            ShellState.detailPage,
            DetailScreen(key: ValueKey(account.id), account: account),
          ),
        ...openPages(shell),
      ],
    );
  }
}
