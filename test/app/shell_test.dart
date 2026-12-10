import 'package:authenticator/app/shell/shell.dart';
import 'package:authenticator/app/shell/shell_state.dart';
import 'package:authenticator/shared/copy_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';
import '../support/widget_harness.dart';

/// A shell showing the open vault, as after choosing it in the list.
ShellState _showing(Harness harness) {
  final shell = ShellState()..selectVault(harness.app.openId);
  addTearDown(shell.dispose);
  return shell;
}

void main() {
  startHeartbeat();

  testWidgets('a first run shows Create vault at every width', (tester) async {
    final harness = await loadHarness(tester);
    for (final size in [phone, tablet, desktop]) {
      await pumpScreen(tester, const Shell(), harness: harness, size: size);
      expect(
        find.widgetWithText(FilledButton, 'Create vault'),
        findsOneWidget,
        reason: '$size',
      );
    }
  });

  testWidgets('an open vault lists its accounts at every width', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    await runReal(tester, () async {
      await harness.createVault('Personal');
      await harness.app.accountActions.import([
        for (var n = 0; n < 3; n++) testAccount(n),
      ]);
    });
    for (final size in [phone, tablet, desktop]) {
      await pumpScreen(
        tester,
        const Shell(),
        harness: harness,
        shell: _showing(harness),
        size: size,
      );
      expect(find.text('Issuer 1'), findsWidgets, reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('a tap copies the code, and opens the account where it shows '
      'beside the list', (tester) async {
    final harness = await loadHarness(tester);
    await runReal(tester, () async {
      await harness.createVault('Personal');
      await harness.app.accountActions.import([testAccount(1)]);
    });
    // The runner's private copy, and the clipboard that clearing reads.
    String? copied;
    const runner = MethodChannel('dev.bitanon.authenticator/clipboard');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger
      ..setMockMethodCallHandler(runner, (call) async {
        copied = call.arguments as String?;
        return false;
      })
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        final arguments = call.arguments;
        if (call.method == 'Clipboard.setData' && arguments is Map) {
          copied = arguments['text'] as String?;
        }
        return call.method == 'Clipboard.getData' ? {'text': copied} : null;
      });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(runner, null)
        ..setMockMethodCallHandler(SystemChannels.platform, null);
    });
    for (final (size, opens) in [
      (phone, false),
      (tablet, true),
      (desktop, true),
    ]) {
      final shell = _showing(harness);
      await pumpScreen(
        tester,
        const Shell(),
        harness: harness,
        shell: shell,
        size: size,
      );
      // Lets the switch from the last width's layout finish.
      await tester.pump(const Duration(seconds: 1));
      copied = null;
      await tester.tap(find.text('Issuer 1'));
      // The copy tries the runner's channel, then the plain clipboard.
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }
      expect(copied, isNotNull, reason: '$size');
      expect(
        shell.accountId,
        opens ? harness.app.accounts.single.id : null,
        reason: '$size',
      );
      // Lets the snackbar and the clipboard clearing finish.
      await tester.pump(clipboardLifetime);
    }
  });

  testWidgets('locking hides the accounts', (tester) async {
    final harness = await loadHarness(tester);
    await runReal(tester, () async {
      await harness.createVault('Personal');
      await harness.app.accountActions.import([testAccount(1)]);
    });
    await pumpScreen(
      tester,
      const Shell(),
      harness: harness,
      shell: _showing(harness),
      size: desktop,
    );
    expect(find.text('Issuer 1'), findsWidgets);
    harness.app.session.lock();
    await tester.pump();
    expect(find.text('Issuer 1'), findsNothing);
  });
}
