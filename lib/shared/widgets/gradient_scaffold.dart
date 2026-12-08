import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'navigation_inset.dart';

/// A scaffold whose body sits on the app's radial background gradient.
class GradientScaffold extends StatelessWidget {
  final AppTheme theme;
  final Widget child;

  const GradientScaffold({super.key, required this.theme, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: theme.bg,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: theme.bgGradient),
        child: SafeArea(
          minimum: EdgeInsets.only(bottom: navigationInset(context)),
          child: child,
        ),
      ),
    );
  }
}
