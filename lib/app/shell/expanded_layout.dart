import 'package:material_ui/material_ui.dart';

import '../../features/unlock/presentation/unlock_screen.dart';
import '../../features/vault/presentation/accounts/vault_screen.dart';
import '../../features/vault/presentation/vault_list/vault_rail.dart';
import '../../shared/app_icons.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/pages.dart';
import '../app_scope.dart';
import 'medium_layout.dart';
import 'shell.dart';
import 'shell_state.dart';

/// Desktops and wide windows: the vault rail, then the accounts and the
/// detail. Pages open in the main area beside the rail.
class ExpandedLayout extends StatelessWidget {
  const ExpandedLayout({super.key, required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final vault = selectedVault(context);
    final open = vault != null && vault.id == app.openId;
    final glow = vault == null ? null : vaultColor(vault.id, vault.color);
    final Widget main = switch (vault) {
      null => const EmptyState(
        icon: AppIcon.lock,
        title: 'Choose a vault',
        message: 'Open a vault from the list to see its accounts.',
      ),
      _ when open => const AccountsAndDetail(switcher: false),
      _ => UnlockScreen(
        key: ValueKey(vault.id),
        vault: vault,
        canGoBack: false,
      ),
    };
    // A Material rather than a Scaffold, so each page's own Scaffold shows
    // the snackbars and keeps them clear of its Add account button.
    return Material(
      color: context.theme.bg,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 300,
            child: Backdrop(
              glow: context.theme.accent,
              child: const SafeArea(right: false, child: VaultRail()),
            ),
          ),
          VerticalDivider(width: 1, color: context.theme.border),
          Expanded(
            child: ShellNavigator(
              navigatorKey: navigatorKey,
              pages: [
                shellPage(
                  ShellState.rootPage,
                  main,
                  glow: glow,
                  besideRail: true,
                  floatingActionButton: open ? addAccountButton(context) : null,
                  floatingActionButtonLocation: const ListPaneEndFloat(),
                ),
                ...openPages(shell, glow: glow, besideRail: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
