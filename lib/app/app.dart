import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../features/accounts/application/time_sync.dart';
import '../shared/app_icons.dart';
import '../shared/theme/app_theme.dart';
import '../shared/theme/material_theme.dart';
import '../shared/widgets/empty_state.dart';
import '../shared/widgets/pages.dart';
import 'app_controller.dart';
import 'app_scope.dart';
import 'shell/shell.dart';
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
  var _covered = false;
  var _wasUnlocked = false;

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

  /// Clears the shell when the open vault locks, and drops a chosen vault
  /// that was deleted.
  void _onAppChanged() {
    final unlocked = _app.isUnlocked;
    if (_wasUnlocked && !unlocked) _shell.reset();
    _wasUnlocked = unlocked;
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
        home: const _Bootstrap(),
        builder: (context, child) => Listener(
          onPointerDown: (_) => _app.session.autoLock.touch(),
          onPointerMove: (_) => _app.session.autoLock.touch(),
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

/// Loads the vault catalog, then shows the shell.
class _Bootstrap extends StatefulWidget {
  const _Bootstrap();

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  late Future<void> _loading = AppScope.appOf(context).init();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError) {
        return const Shell();
      }
      return AppScaffold(
        body: snapshot.hasError
            ? EmptyState(
                icon: AppIcon.warning,
                title: "Bitanon can't reach its storage",
                message:
                    'Your vaults are safe. Check that the app has '
                    'storage access, then try again.',
                action: FilledButton(
                  onPressed: () => setState(
                    () => _loading = AppScope.appOf(context).init(),
                  ),
                  child: const Text('Try again'),
                ),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    },
  );
}
