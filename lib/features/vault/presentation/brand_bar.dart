import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/brand_mark.dart';
import '../../../shared/widgets/lock_button.dart';
import '../../settings/presentation/settings_screen.dart';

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
        onPressed: () => AppScope.shellOf(context).open(settingsPage),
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
