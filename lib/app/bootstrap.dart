import 'package:material_ui/material_ui.dart';

import '../features/unlock/presentation/setup_flow/setup_flow.dart';
import '../features/unlock/presentation/unlock_screen.dart';
import '../shared/widgets/gradient_scaffold.dart';
import 'app_scope.dart';
import 'router.dart';

/// Decides the first screen: Unlock (vault exists) vs Onboarding (first run).
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _decide());
  }

  Future<void> _decide() async {
    final app = AppScope.appOf(context);
    try {
      await app.init();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    final next = app.hasVault ? const UnlockScreen() : const SetupFlow();
    Navigator.pushReplacement(context, appRoute(next));
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppScope.themeOf(context);
    return GradientScaffold(
      theme: theme,
      child: Center(
        child: _failed
            ? TextButton(
                onPressed: () {
                  setState(() => _failed = false);
                  _decide();
                },
                child: const Text('Could not access vault storage. Retry'),
              )
            : SizedBox(
                width: 30,
                height: 30,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: theme.accent,
                ),
              ),
      ),
    );
  }
}
