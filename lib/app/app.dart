import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../features/unlock/presentation/setup_flow.dart';
import '../features/vault/presentation/vaults_screen.dart';
import '../shared/widgets.dart';
import '../shared/theme.dart';
import 'app_controller.dart';

/// Provides the [ThemeController] and [AppController] to the widget tree.
/// Widgets read the resolved theme with `context.theme`.
class AppScope extends InheritedWidget {
  final ThemeController themeController;
  final AppController appController;

  const AppScope({
    super.key,
    required this.themeController,
    required this.appController,
    required super.child,
  });

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in context');
    return scope!;
  }

  static AppController appOf(BuildContext context) => of(context).appController;

  /// The screen to show when no vault is open. Lets a feature return to the
  /// app's landing screen without knowing how that choice is made.
  static Widget rootOf(BuildContext context) => rootScreen(appOf(context));

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      themeController != oldWidget.themeController ||
      appController != oldWidget.appController;
}

/// The screen the app should show when no vault is open.
///
/// The vault chooser is always the landing screen once at least one vault
/// exists; with none, the app starts in the setup flow.
Widget rootScreen(AppController app, {bool onboarding = false}) {
  if (!app.hasVaults) return SetupFlow(showOnboarding: onboarding);
  return const VaultsScreen();
}

/// A slide + fade page transition matching the prototype's screen push
/// (~320ms, cubic-bezier(0.32, 0.72, 0, 1)). Forward slides in from the
/// right; popping reverses it.
Route<T> appRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: const Cubic(0.32, 0.72, 0, 1),
        reverseCurve: const Cubic(0.32, 0.72, 0, 1),
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.18, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Loads the vault catalog before opening the vault list or first-run setup.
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
    final next = rootScreen(app, onboarding: true);
    Navigator.pushReplacement(context, appRoute(next));
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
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
                  color: context.theme.accent,
                ),
              ),
      ),
    );
  }
}

class BitanonApp extends StatefulWidget {
  const BitanonApp({super.key});

  @override
  State<BitanonApp> createState() => _BitanonAppState();
}

class _BitanonAppState extends State<BitanonApp> {
  final AppController _appController = AppController();
  final ThemeController _themeController = ThemeController();

  /// An unlocked vault locks after this long without input.
  static const _idleLimit = Duration(minutes: 2);

  /// When the app left the foreground. Wall-clock time, because monotonic
  /// clocks can stop while a device sleeps.
  DateTime? _hiddenAt;
  Timer? _hiddenLock;
  final _navigator = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;
  Timer? _idle;
  bool _obscured = false;

  @override
  void initState() {
    super.initState();
    _appController.addListener(_resetIdle);
    HardwareKeyboard.instance.addHandler(_keyboardEvent);
    _lifecycle = AppLifecycleListener(
      onInactive: () => setState(() => _obscured = true),
      onHide: _onHide,
      onResume: _onResume,
    );
  }

  Duration get _lockDelay =>
      Duration(seconds: _appController.security.lockSeconds);

  void _onHide() {
    _hiddenAt ??= DateTime.now();
    // Lock in the background when the platform keeps timers running. The
    // check on resume covers platforms that suspend the app instead.
    _hiddenLock ??= Timer(_lockDelay, _lock);
  }

  void _onResume() {
    _hiddenLock?.cancel();
    _hiddenLock = null;
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (hiddenAt != null) {
      final away = DateTime.now().difference(hiddenAt);
      // A negative duration means the clock was set back, so lock anyway.
      if (away.isNegative || away >= _lockDelay) _lock();
    }
    setState(() => _obscured = false);
    _resetIdle();
  }

  bool _keyboardEvent(KeyEvent event) {
    _resetIdle();
    return false;
  }

  void _resetIdle() {
    _idle?.cancel();
    if (_appController.isUnlocked) _idle = Timer(_idleLimit, _lock);
  }

  void _lock() {
    final wasUnlocked = _appController.isUnlocked;
    _appController.lock();
    if (wasUnlocked) {
      _navigator.currentState?.pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => rootScreen(_appController)),
        (_) => false,
      );
    }
  }

  @override
  void dispose() {
    _idle?.cancel();
    _hiddenLock?.cancel();
    HardwareKeyboard.instance.removeHandler(_keyboardEvent);
    _appController.removeListener(_resetIdle);
    _lifecycle.dispose();
    _themeController.dispose();
    _appController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeController,
      builder: (context, _) {
        final theme = _themeController.theme;
        SystemChrome.setSystemUIOverlayStyle(
          theme.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        );
        return AppScope(
          themeController: _themeController,
          appController: _appController,
          child: MaterialApp(
            navigatorKey: _navigator,
            title: 'Bitanon Authenticator',
            debugShowCheckedModeBanner: false,
            theme: theme.material,
            home: const Bootstrap(),
            builder: (context, child) => Stack(
              fit: StackFit.expand,
              children: [
                Listener(
                  onPointerDown: (_) => _resetIdle(),
                  onPointerMove: (_) => _resetIdle(),
                  child: child,
                ),
                if (_obscured)
                  ExcludeSemantics(child: ColoredBox(color: theme.bg)),
              ],
            ),
          ),
        );
      },
    );
  }
}
