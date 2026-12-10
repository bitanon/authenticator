import 'package:material_ui/material_ui.dart';

import '../../utils/app_ticker.dart';
import '../../utils/format.dart';
import '../app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Locks the app, and shows how long until it locks by itself.
class LockButton extends StatelessWidget {
  const LockButton({
    super.key,
    required this.tooltip,
    required this.remaining,
    required this.onPressed,
  });

  final String tooltip;

  /// The time left before the app locks by itself.
  final Duration? Function() remaining;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return ValueListenableBuilder(
      valueListenable: appTick,
      builder: (context, _, _) {
        final left = remaining();
        return Tooltip(
          message: tooltip,
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            label: left == null
                ? 'Lock now'
                : 'Lock now. Locks by itself in ${spokenDuration(left)}',
            excludeSemantics: true,
            child: OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: Space.md),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: Space.sm,
                children: [
                  Icon(
                    AppIcon.lockTimer.data,
                    size: IconSizes.md,
                    color: theme.ring,
                  ),
                  if (left != null)
                    Text(countdown(left), style: theme.mono(15)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
