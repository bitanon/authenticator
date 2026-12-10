import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../logic/state/shell_state.dart';
import '../../screens/first_run/first_run_screen.dart';
import '../../screens/unlock/unlock_screen.dart';
import 'shell.dart';
import 'shell_pages.dart';

/// The app while it is locked, at every window size: first run until the
/// passphrase is set, then the unlock screen. Settings, and on first run
/// restoring, open over it.
class LockedLayout extends StatelessWidget {
  const LockedLayout({super.key, required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return ShellNavigator(
      navigatorKey: navigatorKey,
      pages: [
        shellPage(
          ShellState.rootPage,
          app.hasPassphrase ? const UnlockScreen() : const FirstRunScreen(),
          engraved: true,
        ),
        ...openPages(AppScope.shellOf(context)),
      ],
    );
  }
}
