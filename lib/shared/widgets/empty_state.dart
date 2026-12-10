import 'package:material_ui/material_ui.dart';

import '../app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'basics.dart';

/// What a list shows when it has nothing in it: an icon, a title, one line
/// of text and an optional [action]. It fills its page and scrolls, unless
/// it is [inline], inside a list that scrolls already.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.inline = false,
  });

  final AppIcon icon;
  final String title;
  final String message;
  final Widget? action;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    const padding = EdgeInsets.all(Space.xl);
    final content = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.md,
        children: [
          IconWell(icon: icon, size: 64),
          Text(title, style: theme.headline, textAlign: TextAlign.center),
          Text(message, style: theme.body, textAlign: TextAlign.center),
          if (action case final action?)
            Padding(
              padding: const EdgeInsets.only(top: Space.sm),
              child: action,
            ),
        ],
      ),
    );
    return Center(
      child: inline
          ? Padding(padding: padding, child: content)
          : SingleChildScrollView(padding: padding, child: content),
    );
  }
}
