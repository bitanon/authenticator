import 'package:material_ui/material_ui.dart';

import '../../features/accounts/domain/account.dart';
import '../../features/accounts/presentation/add_account_sheet.dart';
import '../../features/backup/presentation/backup_actions.dart';
import '../../features/backup/presentation/restore/restore_wizard.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/unlock/presentation/create_vault.dart';
import '../../features/vault/domain/vault.dart';
import '../../features/vault/presentation/accounts/account_row.dart';
import '../../features/vault/presentation/deleted_vaults_screen.dart';
import '../../features/vault/presentation/trash_screen.dart';
import '../../shared/actions.dart';
import '../../shared/app_icons.dart';
import '../../shared/command_palette.dart';
import '../../shared/layout.dart';
import '../../shared/widgets/pages.dart';
import '../app_actions.dart';
import '../app_scope.dart';
import 'compact_layout.dart';
import 'expanded_layout.dart';
import 'medium_layout.dart';
import 'shell_state.dart';

/// The app once storage is loaded: one layout for the window size, the
/// app-wide shortcuts and the command palette.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app, shell]),
      builder: (context, _) {
        final size = app.hasVaults ? context.windowSize : WindowSize.compact;
        return CallbackShortcuts(
          bindings: {
            for (final (action, run) in _shortcuts(context))
              action.activator!: run,
          },
          child: FocusScope(
            autofocus: true,
            child: switch (size) {
              WindowSize.compact => CompactLayout(navigatorKey: _navigator),
              WindowSize.medium => MediumLayout(navigatorKey: _navigator),
              WindowSize.expanded => ExpandedLayout(navigatorKey: _navigator),
            },
          ),
        );
      },
    );
  }

  List<(AppAction, VoidCallback)> _shortcuts(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    return [
      (AppActions.palette, () => showCommandPalette(context, _commands())),
      (AppActions.settings, () => shell.open(settingsPage)),
      if (app.isUnlocked) ...[
        (AppActions.lock, app.session.lock),
        (AppActions.search, shell.searchFocus.requestFocus),
      ],
    ];
  }

  List<Command> _commands() {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    Command command(AppAction action, VoidCallback run) =>
        Command(action.label, action.icon, run, hint: action.keys);
    return [
      if (app.isUnlocked) ...[
        command(AppActions.lock, app.session.lock),
        command(AppActions.addAccount, () => openAddAccount(context)),
        command(AppActions.trash, () => shell.open(trashPage)),
        command(AppActions.backUp, () => backUpOpenVault(context)),
      ],
      command(AppActions.settings, () => shell.open(settingsPage)),
      command(AppActions.backUpAll, () => backUpAllVaults(context)),
      command(AppActions.restoreBackup, () => shell.open(restorePage)),
      command(AppActions.newVault, () => shell.open(createVaultPage)),
      if (app.deletedVaults.isNotEmpty)
        command(AppActions.deletedVaults, () => shell.open(deletedVaultsPage)),
      for (final vault in app.vaults)
        Command(
          'Open ${vault.name}',
          vault.id == app.openId ? AppIcon.unlocked : AppIcon.lock,
          () => shell.selectVault(vault.id),
        ),
      // The palette can outlive the vault, as when it locks while open, so
      // each copy looks the account up in the vault open at that moment.
      for (final account in app.accounts)
        Command(
          'Copy ${account.issuer.isEmpty ? account.label : account.issuer}',
          AppIcon.copy,
          () {
            final current = app.accounts
                .where((item) => item.id == account.id)
                .firstOrNull;
            if (current != null) copyCode(context, current);
          },
          hint: account.issuer.isEmpty ? null : account.label,
        ),
    ];
  }
}

/// The chosen vault, while it is still in use.
VaultRecord? selectedVault(BuildContext context) {
  final id = AppScope.shellOf(context).vaultId;
  return AppScope.appOf(context).vaults.where((v) => v.id == id).firstOrNull;
}

/// The chosen account, while its vault is open and it is still there.
Account? selectedAccount(BuildContext context) {
  final app = AppScope.appOf(context);
  final id = AppScope.shellOf(context).accountId;
  if (id == null || selectedVault(context)?.id != app.openId) return null;
  return app.accounts.where((account) => account.id == id).firstOrNull;
}

/// The page for [child] in a shell navigator.
Page<void> shellPage(
  String name,
  Widget child, {
  Color? glow,
  bool besideRail = false,
  bool engraved = false,
  Widget? floatingActionButton,
  FloatingActionButtonLocation? floatingActionButtonLocation,
}) => MaterialPage(
  key: ValueKey(name),
  name: name,
  child: AppScaffold(
    glow: glow,
    besideRail: besideRail,
    engraved: engraved,
    floatingActionButton: floatingActionButton,
    floatingActionButtonLocation: floatingActionButtonLocation,
    body: child,
  ),
);

/// The pages opened over the panes. A vault's pages glow in [glow].
List<Page<void>> openPages(
  ShellState shell, {
  Color? glow,
  bool besideRail = false,
}) => [
  for (final page in shell.pages)
    shellPage(
      page.name,
      Builder(builder: page.builder),
      glow: page.ofVault ? glow : null,
      besideRail: besideRail,
    ),
];

/// A navigator over [pages] that tells the shell when the user leaves one,
/// and takes the system back gesture.
class ShellNavigator extends StatelessWidget {
  const ShellNavigator({
    super.key,
    required this.navigatorKey,
    required this.pages,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final List<Page<void>> pages;

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<Object?>(
    onPopWithResult: (_) => navigatorKey.currentState?.maybePop(),
    // Each route's barrier hides the semantics of whatever was painted
    // before it in the same container, such as the vault rail. A container
    // of its own keeps that inside the navigator.
    child: Semantics(
      container: true,
      child: Navigator(
        key: navigatorKey,
        pages: pages,
        onDidRemovePage: (page) => AppScope.shellOf(context).left(page.name),
      ),
    ),
  );
}
