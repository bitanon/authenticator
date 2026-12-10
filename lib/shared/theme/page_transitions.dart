import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A short slide and fade, or none when the system asks for reduced
/// motion.
class SlideFadeTransitions extends PageTransitionsBuilder {
  const SlideFadeTransitions();

  @override
  Duration get transitionDuration => Motion.medium;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(parent: animation, curve: Motion.curve);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0.12, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
