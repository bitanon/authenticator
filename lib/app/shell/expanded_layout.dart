import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../logic/state/shell_state.dart';
import '../../screens/accounts/accounts_screen.dart';
import '../../screens/vault_list/vault_list_screen.dart';
import '../../shared/app_icons.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/pages.dart';
import 'medium_layout.dart';
import 'shell.dart';
import 'shell_pages.dart';

/// Desktops and wide windows: the vault rail, then the accounts and the
/// detail. Pages open in the main area beside the rail.
class ExpandedLayout extends StatelessWidget {
  const ExpandedLayout({super.key, required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) {
    final shell = AppScope.shellOf(context);
    final vault = selectedVault(context);
    final glow = vault == null
        ? null
        : vaultColor(vault.id, vault.record.color);
    final Widget main = switch (vault) {
      null when AppScope.appOf(context).vaults.isEmpty => const EmptyState(
        icon: AppIcon.vault,
        title: 'No vaults in use',
        message:
            'Create a vault, or restore one from Archived vaults in Settings.',
      ),
      null => const EmptyState(
        icon: AppIcon.vault,
        title: 'Choose a vault',
        message: 'Choose a vault from the list to see its accounts.',
      ),
      _ => AccountsAndDetail(key: ValueKey(vault.id), switcher: false),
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
                  floatingActionButton: addAccountButton(context),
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
