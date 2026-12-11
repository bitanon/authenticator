import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../shared/app_icons.dart';
import '../../shared/overlays.dart';
import '../../shared/prompts/back_up.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/basics.dart';

/// Shown while there are changes that no backup holds yet. Dismissing it
/// holds until the next change.
class BackupBanner extends StatelessWidget {
  const BackupBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final app = AppScope.appOf(context);
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final message = Text(
      'Changes since the last backup.',
      style: theme.secondary.copyWith(color: theme.text),
    );
    final backUp = TextButton(
      onPressed: () => backUpAllVaults(context),
      child: const Text('Back up'),
    );
    return Panel(
      color: theme.remind,
      borderColor: theme.remindLine,
      padding: const EdgeInsets.fromLTRB(
        Space.md,
        Space.sm,
        Space.xs,
        Space.sm,
      ),
      child: Row(
        spacing: Space.md,
        children: [
          if (!large) const IconWell(icon: AppIcon.backup, size: 36),
          Expanded(
            // Large text gives the message the room, with the button below.
            child: large
                ? Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [message, backUp],
                  )
                : message,
          ),
          if (!large) backUp,
          IconButton(
            tooltip: 'Dismiss until the next change',
            icon: Icon(AppIcon.close.data),
            onPressed: () => runAction(context, app.backups.dismissReminder),
          ),
        ],
      ),
    );
  }
}
