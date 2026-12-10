import 'package:material_ui/material_ui.dart';

import '../../features/accounts/presentation/detail/detail_screen.dart';
import '../../features/unlock/presentation/unlock_screen.dart';
import '../../features/vault/presentation/accounts/vault_screen.dart';
import '../../features/vault/presentation/vault_list/vaults_screen.dart';
import '../../shared/app_icons.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/empty_state.dart';
import '../app_scope.dart';
import 'shell.dart';
import 'shell_state.dart';

/// Tablets and mid-size windows: accounts and detail side by side, with a
/// vault switcher in the header. With no vault chosen, the vault list
/// fills the window.
class MediumLayout extends StatelessWidget {
  const MediumLayout({super.key, required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final vault = selectedVault(context);
    final open = vault != null && vault.id == app.openId;
    final glow = vault == null ? null : vaultColor(vault.id, vault.color);
    final Widget main = switch (vault) {
      null => const VaultsScreen(),
      _ when open => const AccountsAndDetail(switcher: true),
      _ => UnlockScreen(key: ValueKey(vault.id), vault: vault),
    };
    return ShellNavigator(
      navigatorKey: navigatorKey,
      pages: [
        shellPage(
          ShellState.rootPage,
          PopScope(
            canPop: vault == null,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) shell.selectVault(null);
            },
            child: main,
          ),
          glow: glow,
          floatingActionButton: open ? addAccountButton(context) : null,
          floatingActionButtonLocation: const ListPaneEndFloat(),
        ),
        ...openPages(shell, glow: glow),
      ],
    );
  }
}

/// The width of the accounts list beside the detail, in a pane [width]
/// wide.
double listPaneWidth(double width) => (width * 0.46).clamp(340, 460);

/// Floats a button at the end of the accounts list, at the height Material
/// gives it, so snackbars still keep clear of it.
class ListPaneEndFloat extends FloatingActionButtonLocation {
  const ListPaneEndFloat();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry geometry) => Offset(
    listPaneWidth(geometry.scaffoldSize.width) -
        geometry.floatingActionButtonSize.width -
        Space.lg,
    FloatingActionButtonLocation.endFloat.getOffset(geometry).dy,
  );
}

/// The open vault's accounts beside the chosen account's detail.
class AccountsAndDetail extends StatelessWidget {
  const AccountsAndDetail({super.key, required this.switcher});

  /// Whether the accounts header offers the vault switcher.
  final bool switcher;

  @override
  Widget build(BuildContext context) {
    final account = selectedAccount(context);
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: listPaneWidth(constraints.maxWidth),
            child: VaultScreen(switcher: switcher, inPane: true),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: account == null
                ? const EmptyState(
                    icon: AppIcon.forward,
                    title: 'Choose an account',
                    message: 'Its code, details and actions show here.',
                  )
                : DetailScreen(
                    key: ValueKey(account.id),
                    account: account,
                    inPane: true,
                  ),
          ),
        ],
      ),
    );
  }
}
