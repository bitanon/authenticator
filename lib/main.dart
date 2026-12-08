import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app_scope.dart';
import 'app/bootstrap.dart';
import 'features/unlock/presentation/unlock_screen.dart';
import 'features/vault/application/app_controller.dart';
import 'shared/theme/app_theme.dart';
import 'shared/time/ticker.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppTicker.instance; // start the global heartbeat
  runApp(const BitanonApp());
}

class BitanonApp extends StatefulWidget {
  const BitanonApp({super.key});

  @override
  State<BitanonApp> createState() => _BitanonAppState();
}

class _BitanonAppState extends State<BitanonApp> {
  final ThemeController _themeController = ThemeController();
  final AppController _appController = AppController();

  final _navigator = GlobalKey<NavigatorState>();
  final _away = Stopwatch();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_appController.isUnlocked) _away.start();
      },
      onResume: () {
        if (!_away.isRunning) return;
        _away.stop();
        if (_appController.isUnlocked &&
            _away.elapsed.inSeconds >= _appController.security.lockSeconds) {
          _appController.lock();
          _navigator.currentState?.pushAndRemoveUntil(
            MaterialPageRoute<void>(builder: (_) => const UnlockScreen()),
            (_) => false,
          );
        }
        _away.reset();
      },
    );
  }

  @override
  void dispose() {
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
          theme: theme,
          themeController: _themeController,
          appController: _appController,
          child: MaterialApp(
            navigatorKey: _navigator,
            title: 'Bitanon Authenticator',
            debugShowCheckedModeBanner: false,
            theme: _materialTheme(theme),
            home: const Bootstrap(),
          ),
        );
      },
    );
  }

  ThemeData _materialTheme(AppTheme t) {
    return ThemeData(
      brightness: t.dark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: t.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: t.accent,
        brightness: t.dark ? Brightness.dark : Brightness.light,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: t.accent,
        selectionColor: t.accent.withValues(alpha: 0.3),
        selectionHandleColor: t.accent,
      ),
    );
  }
}
