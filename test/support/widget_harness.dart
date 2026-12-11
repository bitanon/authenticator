import 'package:authenticator/logic/state/app_scope.dart';
import 'package:authenticator/logic/state/shell_state.dart';
import 'package:authenticator/shared/theme/app_theme.dart';
import 'package:authenticator/shared/theme/material_theme.dart';
import 'package:authenticator/utils/app_ticker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness.dart';

/// Window sizes for the compact, medium and expanded layouts.
const phone = Size(400, 800);
const tablet = Size(900, 800);
const desktop = Size(1400, 900);

/// Starts the app's heartbeat on the real clock. Widget tests run on a fake
/// one, which fails a test that leaves a periodic timer running.
void startHeartbeat() => setUpAll(() => AppTicker.instance);

/// An app on its own temporary folder. Storage and key derivation run on
/// the real clock, outside the fake one widget tests use.
Future<Harness> loadHarness(WidgetTester tester) async {
  final harness = (await tester.runAsync(Harness.create))!;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(harness.dispose);
  });
  return harness;
}

/// Pumps [child] as the app shows it: its dark theme, a window of [size],
/// and [harness]'s app and [shell] in scope.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget child, {
  required Harness harness,
  ShellState? shell,
  Size size = phone,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      app: harness.app,
      shell: shell ?? ShellState(),
      child: MaterialApp(
        theme: AppTheme.darkTheme.material,
        home: child,
      ),
    ),
  );
  await tester.pump();
}

/// Lets storage work started by the widgets run on the real clock, then
/// the widgets catch up.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Runs [work] on the real clock, then lets the widgets catch up.
Future<T?> runReal<T>(WidgetTester tester, Future<T> Function() work) async {
  final result = await tester.runAsync(work);
  await tester.pump();
  return result;
}
