import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme/tokens.dart';

/// The layout a window width calls for: single pages, two panes, or three.
enum WindowSize {
  compact,
  medium,
  expanded;

  static WindowSize forWidth(double width) => width < 700
      ? compact
      : width < 1100
      ? medium
      : expanded;
}

extension WindowSizeContext on BuildContext {
  WindowSize get windowSize =>
      WindowSize.forWidth(MediaQuery.sizeOf(this).width);
}

/// Centers [child] in a column no wider than [maxWidth], with side padding
/// that grows on wider panes.
class ResponsiveBody extends StatelessWidget {
  const ResponsiveBody({super.key, this.maxWidth = 640, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.maxWidth < 600 ? Space.lg : Space.xl;
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth + side * 2),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Bottom edge reserved for system navigation while the keyboard is
/// closed.
double navigationInset(BuildContext context) {
  if (MediaQuery.viewInsetsOf(context).bottom > 0) return 0;
  return math.max(
    MediaQuery.viewPaddingOf(context).bottom,
    MediaQuery.systemGestureInsetsOf(context).bottom,
  );
}
