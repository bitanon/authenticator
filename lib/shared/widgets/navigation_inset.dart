import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Bottom edge reserved for system navigation while the keyboard is closed.
double navigationInset(BuildContext context) {
  if (MediaQuery.viewInsetsOf(context).bottom > 0) return 0;
  return math.max(
    MediaQuery.viewPaddingOf(context).bottom,
    MediaQuery.systemGestureInsetsOf(context).bottom,
  );
}
