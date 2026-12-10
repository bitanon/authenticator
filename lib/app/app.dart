import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/state/app_controller.dart';
import '../logic/state/app_scope.dart';
import '../logic/state/shell_state.dart';
import '../screens/startup/startup_screen.dart';
import '../services/time/time_sync.dart';
import '../shared/theme/app_theme.dart';
import '../shared/theme/material_theme.dart';
import '../vault/session/auto_lock.dart';
import 'shell/shell.dart';

final _darkTheme = AppTheme.darkTheme.material;
final _lightTheme = AppTheme.lightTheme.material;

/// iOS and Android show the app in the app switcher, so a cover hides it
/// while the app is inactive. Desktops keep it visible, so a code can be
/// copied into another window.
bool get _coversInSwitcher =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);

class BitanonApp extends StatefulWidget {
  const BitanonApp({super.key});

  @override
  State<BitanonApp> createState() => _BitanonAppState();
}

class _BitanonAppState extends State<BitanonApp> {
  final _app = AppController();
  final _shell = ShellState();
  late final AppLifecycleListener _lifecycle;

  /// Checks the auto-lock deadline. Timers may stop in the background, so
  /// resuming checks it too.
  late final Timer _clock;

  /// Corrects code time when the device clock is off.
  final _time = TimeSync();
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  var _covered = false;
  var _epoch = 0;

  @override
  void initState() {
    super.initState();
    _app.addListener(_onAppChanged);
    HardwareKeyboard.instance.addHandler(_onKey);
    _lifecycle = AppLifecycleListener(
      onInactive: () => _cover(true),
      onHide: _app.session.autoLock.hidden,
      onResume: () {
        _app.session.autoLock.check();
        _cover(false);
        unawaited(_time.refresh());
      },
    );
    unawaited(_time.refresh());
    _clock = Timer.periodic(
      AutoLock.checkEvery,
      (_) => _app.session.autoLock.check(),
    );
  }

  void _cover(bool covered) {
    if (_coversInSwitcher && covered != _covered) {
      setState(() => _covered = covered);
    }
  }

  bool _onKey(KeyEvent event) {
    _app.session.autoLock.touch();
    return false;
  }

  /// On a lock, closes pages, prompts, menus and messages, which may show
  /// account names. Drops a chosen vault that is gone or archived.
  void _onAppChanged() {
    final epoch = _app.session.epoch;
    if (epoch != _epoch) {
      _epoch = epoch;
      _shell.reset();
      _navigator.currentState?.popUntil((route) => route.isFirst);
      _messenger.currentState?.clearSnackBars();
    }
    if (_app.isUnlocked) {
      _shell.keepVaultIn([for (final vault in _app.vaults) vault.id]);
    }
  }

  @override
  void dispose() {
    _clock.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    _app.removeListener(_onAppChanged);
    _lifecycle.dispose();
    _shell.dispose();
    _app.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    app: _app,
    shell: _shell,
    child: ListenableBuilder(
      listenable: _app,
      builder: (context, _) => MaterialApp(
        title: 'Bitanon Authenticator',
        debugShowCheckedModeBanner: false,
        theme: _lightTheme,
        darkTheme: _darkTheme,
        themeMode: _app.settings.theme,
        navigatorKey: _navigator,
        scaffoldMessengerKey: _messenger,
        home: const StartupScreen(ready: Shell()),
        builder: (context, child) => Listener(
          // Any pointer use is activity: taps, drags, hovering, the scroll
          // wheel and trackpad gestures.
          onPointerDown: (_) => _app.session.autoLock.touch(),
          onPointerMove: (_) => _app.session.autoLock.touch(),
          onPointerHover: (_) => _app.session.autoLock.touch(),
          onPointerSignal: (_) => _app.session.autoLock.touch(),
          onPointerPanZoomUpdate: (_) => _app.session.autoLock.touch(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ?child,
              if (_covered)
                ExcludeSemantics(child: ColoredBox(color: context.theme.bg)),
            ],
          ),
        ),
      ),
    ),
  );
}
