import 'package:authenticator/app/shell/shell.dart';
import 'package:authenticator/logic/state/shell_state.dart';
import 'package:authenticator/services/clipboard.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/harness.dart';
import '../../support/widget_harness.dart';

/// A shell showing vault [id], as after choosing it in the list.
ShellState _showing(String id) {
  final shell = ShellState()..selectVault(id);
  addTearDown(shell.dispose);
  return shell;
}

void main() {
  startHeartbeat();

  testWidgets('a first run asks for the passphrase at every width', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    for (final size in [phone, tablet, desktop]) {
      await pumpScreen(tester, const Shell(), harness: harness, size: size);
      expect(
        find.widgetWithText(FilledButton, 'Set passphrase'),
        findsOneWidget,
        reason: '$size',
      );
    }
  });

  testWidgets('an open vault lists its accounts at every width', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    final id = (await runReal(tester, () async {
      final id = await harness.setUp();
      await harness.app.accountActions.import(id, [
        for (var n = 0; n < 3; n++) testAccount(n),
      ]);
      return id;
    }))!;
    for (final size in [phone, tablet, desktop]) {
      await pumpScreen(
        tester,
        const Shell(),
        harness: harness,
        shell: _showing(id),
        size: size,
      );
      expect(find.text('Issuer 1'), findsWidgets, reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('a tap copies the code, and opens the account where it shows '
      'beside the list', (tester) async {
    final harness = await loadHarness(tester);
    final id = (await runReal(tester, () async {
      final id = await harness.setUp();
      await harness.app.accountActions.add(id, testAccount(1));
      return id;
    }))!;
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
      final shell = _showing(id);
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
        opens ? harness.accountsOf(id).single.id : null,
        reason: '$size',
      );
      // Lets the snackbar and the clipboard clearing finish.
      await tester.pump(clipboardLifetime);
    }
  });

  testWidgets('switching vaults shows their accounts without a prompt', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    final (personal, work) = (await runReal(tester, () async {
      final personal = await harness.setUp();
      final work = await harness.createVault('Work');
      await harness.app.accountActions.add(personal, testAccount(1));
      await harness.app.accountActions.add(work, testAccount(2));
      return (personal, work);
    }))!;
    final shell = _showing(personal);
    await pumpScreen(
      tester,
      const Shell(),
      harness: harness,
      shell: shell,
      size: desktop,
    );
    expect(find.text('Issuer 1'), findsWidgets);
    shell.selectVault(work);
    await tester.pump();
    expect(find.text('Issuer 2'), findsWidgets);
    expect(find.text('Issuer 1'), findsNothing);
    expect(harness.app.isUnlocked, isTrue);
  });

  testWidgets('locking hides every vault and keeps the choice', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    final id = (await runReal(tester, () async {
      final id = await harness.setUp();
      await harness.app.accountActions.add(id, testAccount(1));
      return id;
    }))!;
    final shell = _showing(id);
    for (final size in [phone, desktop]) {
      await runReal(tester, () => harness.app.session.unlock(passphrase));
      await pumpScreen(
        tester,
        const Shell(),
        harness: harness,
        shell: shell,
        size: size,
      );
      expect(find.text('Issuer 1'), findsWidgets, reason: '$size');
      harness.app.session.lock();
      await tester.pump();
      expect(find.text('Issuer 1'), findsNothing, reason: '$size');
      expect(find.text('Unlock Bitanon'), findsOneWidget, reason: '$size');
      expect(shell.vaultId, id, reason: '$size');
    }
  });
}
