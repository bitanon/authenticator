import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_pages.dart';
import '../../logic/state/shell_state.dart';
import '../../screens/archived_accounts/archived_accounts_screen.dart';
import '../../screens/archived_vaults/archived_vaults_screen.dart';
import '../../screens/enter_setup_key/enter_setup_key_screen.dart';
import '../../screens/export/export_screen.dart';
import '../../screens/restore/restore_screen.dart';
import '../../screens/review/review_screen.dart';
import '../../screens/scan/scan_screen.dart';
import '../../screens/settings/settings_screen.dart';
import '../../shared/widgets/pages.dart';

/// The screen for [page]. A page with no screen here fails to compile.
Widget screenFor(AppPage page) => switch (page) {
  SettingsPage() => const SettingsScreen(),
  ArchivedAccountsPage() => const ArchivedAccountsScreen(),
  ArchivedVaultsPage() => const ArchivedVaultsScreen(),
  RestorePage() => const RestoreScreen(),
  ScanPage() => const ScanScreen(),
  EnterSetupKeyPage() => const EnterSetupKeyScreen(),
  ExportPage(:final accounts) => ExportScreen(accounts: accounts),
  ReviewPage() => ReviewScreen(page: page),
};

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
      screenFor(page),
      glow: page.ofVault ? glow : null,
      besideRail: besideRail,
    ),
];
