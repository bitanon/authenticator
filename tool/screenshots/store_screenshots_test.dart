// Captures the app's screens for the store screenshots. Not part of the
// test suite: run it with
//
//     flutter test tool/screenshots/store_screenshots_test.dart
//
// It writes PNGs to brand/captures, which the brand kit frames.
import 'package:authenticator/logic/state/app_pages.dart';
import 'package:authenticator/logic/state/shell_state.dart';
import 'package:authenticator/shared/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support/harness.dart';
import '../../test/support/widget_harness.dart';
import 'sample_vaults.dart';
import 'screenshot_app.dart';

/// Turns the backup reminder on or off. It stays off for the accounts, so
/// its banner leaves the list alone, and on for the settings.
Future<void> _remind(
  WidgetTester tester,
  Harness harness, {
  required bool on,
}) => runReal(tester, () {
  final app = harness.app;
  return app.updateSettings(app.settings.copyWith(backupReminder: on));
});

/// The phone: first run, then a vault, an account, adding one, settings,
/// the light theme and unlocking.
Future<(String, String)> _phone(WidgetTester tester, Harness harness) async {
  final shell = ShellState();
  addTearDown(shell.dispose);
  await pumpApp(tester, harness, shell);
  await tester.enterText(find.byType(TextField).first, passphrase);
  await capture(tester, 'first-run');

  final ids = (await runReal(tester, () => fillSampleVaults(harness)))!;
  final (personal, _) = ids;
  await _remind(tester, harness, on: false);
  await capture(tester, 'vaults');

  shell.selectVault(personal);
  await capture(tester, 'accounts');

  shell.selectAccount(harness.accountsOf(personal).first.id);
  await capture(tester, 'detail');
  shell.selectAccount(null);
  await pumpFrames(tester);

  await tester.tap(find.byTooltip('Add account'));
  await capture(tester, 'add');
  await tester.tapAt(const Offset(200, 120));
  await pumpFrames(tester);

  await _remind(tester, harness, on: true);
  shell.open(const AppPage.settings());
  await pumpFrames(tester);
  await tester.drag(find.byType(Scrollable).last, const Offset(0, -472));
  await capture(tester, 'security', inStep: true);
  shell.close<SettingsPage>();
  await _remind(tester, harness, on: false);

  await pumpApp(tester, harness, shell, theme: AppTheme.lightTheme);
  await capture(tester, 'accounts-light');
  return ids;
}

/// A foldable: open flat with an account beside the list, square and on its
/// side, then folded.
Future<void> _foldable(
  WidgetTester tester,
  Harness harness,
  String personal,
) async {
  final shell = ShellState()..selectVault(personal);
  addTearDown(shell.dispose);
  final accounts = harness.accountsOf(personal);
  shell.selectAccount(accounts.first.id);
  await pumpApp(tester, harness, shell, device: unfolded);
  await capture(tester, 'fold-open');

  shell.selectAccount(accounts[1].id);
  await pumpApp(tester, harness, shell, device: unfoldedWide);
  await capture(tester, 'fold-wide');

  shell.selectAccount(null);
  await pumpApp(tester, harness, shell, device: folded);
  await capture(tester, 'fold-outer');
}

/// A tablet on its side, named [prefix]: a vault with an account open, a
/// second vault, adding an account, and the light theme.
Future<void> _tablet(
  WidgetTester tester,
  Harness harness,
  (String, String) ids,
  Device device,
  String prefix,
) async {
  final (personal, work) = ids;
  final shell = ShellState()..selectVault(personal);
  addTearDown(shell.dispose);
  shell.selectAccount(harness.accountsOf(personal).first.id);
  await pumpApp(tester, harness, shell, device: device);
  await capture(tester, '$prefix-accounts');

  shell
    ..selectVault(work)
    ..selectAccount(harness.accountsOf(work)[2].id);
  await capture(tester, '$prefix-work');

  shell
    ..selectVault(personal)
    ..selectAccount(null);
  await pumpFrames(tester);
  await tester.tap(find.byTooltip('Add account'));
  await capture(tester, '$prefix-add');
  await tester.tapAt(const Offset(40, 300));
  await pumpFrames(tester);

  shell.selectAccount(harness.accountsOf(personal)[1].id);
  await pumpApp(
    tester,
    harness,
    shell,
    device: device,
    theme: AppTheme.lightTheme,
  );
  await capture(tester, '$prefix-light');
}

/// A Chromebook window: a vault with an account open, the command palette,
/// settings, and the light theme.
Future<void> _chromebook(
  WidgetTester tester,
  Harness harness,
  String personal,
) async {
  final shell = ShellState()..selectVault(personal);
  addTearDown(shell.dispose);
  final accounts = harness.accountsOf(personal);
  shell.selectAccount(accounts.first.id);
  await pumpApp(tester, harness, shell, device: chromebook);
  await capture(tester, 'chromebook-accounts');

  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await capture(tester, 'chromebook-palette');
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await pumpFrames(tester);

  shell.open(const AppPage.settings());
  await capture(tester, 'chromebook-settings', inStep: true);
  shell.close<SettingsPage>();

  shell.selectAccount(accounts[1].id);
  await pumpApp(
    tester,
    harness,
    shell,
    device: chromebook,
    theme: AppTheme.lightTheme,
  );
  await capture(tester, 'chromebook-light');
}

Future<void> _unlock(WidgetTester tester, Harness harness) async {
  final shell = ShellState();
  addTearDown(shell.dispose);
  harness.app.session.lock();
  await pumpApp(tester, harness, shell);
  await tester.enterText(find.byType(TextField), 'Correct horse');
  await capture(tester, 'unlock');
}

void main() {
  startHeartbeat();

  testWidgets('store screenshots', (tester) async {
    await tester.runAsync(loadFonts);
    final harness = await loadHarness(tester);
    debugDisableShadows = false;
    try {
      final ids = await _phone(tester, harness);
      await _foldable(tester, harness, ids.$1);
      await _tablet(tester, harness, ids, tablet7, 'tablet7');
      await _tablet(tester, harness, ids, tablet10, 'tablet10');
      await _chromebook(tester, harness, ids.$1);
      await _tablet(tester, harness, ids, xr, 'xr');
      await _unlock(tester, harness);
    } finally {
      debugDisableShadows = true;
    }
  });
}
