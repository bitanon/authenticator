import 'package:authenticator/app/shell/shell.dart';
import 'package:authenticator/app/shell/shell_state.dart';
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
