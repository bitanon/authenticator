import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../actions.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'basics.dart';
import 'brand_mark.dart';
import 'lock_button.dart';

/// The brand at the top of a page, then [HeaderButtons].
class BrandBar extends StatelessWidget {
  const BrandBar({super.key});

  @override
  Widget build(BuildContext context) => Row(
    spacing: Space.sm,
    children: [
      const BrandMark(),
      Expanded(child: Text('Bitanon', style: context.theme.title)),
      const HeaderButtons(),
    ],
  );
}

/// The end of a page header: the lock button while the app is unlocked,
/// then Settings.
class HeaderButtons extends StatelessWidget {
  const HeaderButtons({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: Space.sm,
    children: [
      if (AppScope.appOf(context).isUnlocked) const AppLockButton(),
      IconSquareButton.action(
        AppActions.settings,
        onPressed: () =>
            AppScope.shellOf(context).open(const AppPage.settings()),
      ),
    ],
  );
}

/// Locks the app, and shows the time left before it locks by itself.
class AppLockButton extends StatelessWidget {
  const AppLockButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return LockButton(
      tooltip: AppActions.lock.tooltip,
      remaining: () => switch (app.session.autoLock.deadline) {
        final deadline? => deadline.difference(app.now()),
        null => null,
      },
      onPressed: app.session.lock,
    );
  }
}
