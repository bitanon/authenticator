import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../features/accounts/application/time_sync.dart';
import '../shared/theme/app_theme.dart';
import '../shared/theme/material_theme.dart';
import 'app_controller.dart';
import 'app_scope.dart';
import 'bootstrap.dart';
import 'shell/shell_state.dart';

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
  String? _openId;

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
      const Duration(seconds: 1),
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

  /// On a lock, clears the shell and closes prompts and menus, which may
  /// show account names. When the open vault changes, drops messages such
  /// as Undo that belong to the old one. Drops a chosen vault that was
  /// deleted.
  void _onAppChanged() {
    final epoch = _app.session.epoch;
    final openId = _app.openId;
    if (epoch != _epoch) {
      _epoch = epoch;
      _shell.reset();
      _navigator.currentState?.popUntil((route) => route.isFirst);
    }
    if (openId != _openId) {
      _openId = openId;
      _messenger.currentState?.clearSnackBars();
    }
    final chosen = _shell.vaultId;
    if (chosen != null && !_app.vaults.any((vault) => vault.id == chosen)) {
      _shell.selectVault(null);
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
        home: const Bootstrap(),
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
