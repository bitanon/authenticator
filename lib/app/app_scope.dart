import 'package:material_ui/material_ui.dart';

import '../shared/errors.dart';
import '../vault/model/account.dart';
import '../vault/model/vault_data.dart';
import 'app_controller.dart';
import 'shell/shell_state.dart';

/// Gives the widget tree the [AppController] and the [ShellState]. A widget
/// that reads either rebuilds when it changes, so a `const` screen inside a
/// route still shows the latest state.
class AppScope extends InheritedNotifier<Listenable> {
  AppScope({
    super.key,
    required this.app,
    required this.shell,
    required super.child,
  }) : super(notifier: Listenable.merge([app, shell]));

  final AppController app;
  final ShellState shell;

  static AppScope _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  static AppController appOf(BuildContext context) => _of(context).app;
  static ShellState shellOf(BuildContext context) => _of(context).shell;
}

/// The vault on screen: the one chosen in the shell, while it is in use and
/// the app is unlocked. Pages opened over it belong to it, since choosing
/// another vault closes them.
Vault? selectedVault(BuildContext context) {
  final id = AppScope.shellOf(context).vaultId;
  final vault = id == null ? null : AppScope.appOf(context).data.byId(id);
  return vault == null || vault.record.isArchived ? null : vault;
}

/// The ID of the vault on screen, for an action on it. Call it inside the
/// action, as in `runAction`: it throws [AppError.staleRevision] when no
/// vault is chosen, as when it went away meanwhile.
String shownVaultId(BuildContext context) =>
    AppScope.shellOf(context).vaultId ?? (throw AppError.staleRevision);

/// Account [id] while it is still in the vault on screen.
Account? accountOnScreen(BuildContext context, String? id) {
  final accounts = selectedVault(context)?.contents.accounts;
  return accounts?.where((account) => account.id == id).firstOrNull;
}

/// The chosen account, while it is still in the vault on screen.
Account? selectedAccount(BuildContext context) =>
    accountOnScreen(context, AppScope.shellOf(context).accountId);
