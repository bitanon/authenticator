import 'package:authenticator/screens/unlock/unlock_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/harness.dart';
import '../../support/widget_harness.dart';

void main() {
  startHeartbeat();

  /// An app with biometric unlock on, locked.
  Future<Harness> lockedWithBiometrics(WidgetTester tester) async {
    final harness = await loadHarness(tester);
    harness.keys.supportsBiometric = true;
    await tester.runAsync(
      () => harness.app.passphrase.setUp(passphrase, biometric: true),
    );
    harness.app.session.lock();
    return harness;
  }

  Finder biometricButton() =>
      find.widgetWithText(OutlinedButton, 'Use biometrics');

  bool enabled(WidgetTester tester) =>
      tester.widget<OutlinedButton>(biometricButton()).onPressed != null;

  testWidgets('waits for a tap before asking for biometrics', (tester) async {
    final harness = await lockedWithBiometrics(tester);
    final reads = harness.keys.reads;
    await pumpScreen(
      tester,
      const Scaffold(body: UnlockScreen()),
      harness: harness,
    );
    await tester.pump();
    expect(harness.keys.reads, reads);
    expect(biometricButton(), findsOneWidget);
    expect(enabled(tester), isTrue);
  });

  testWidgets('a cancelled check can be tried again', (tester) async {
    final harness = await lockedWithBiometrics(tester);
    await pumpScreen(
      tester,
      const Scaffold(body: UnlockScreen()),
      harness: harness,
    );

    harness.keys.failReads = true;
    await tester.tap(biometricButton());
    await settle(tester);
    expect(harness.app.isUnlocked, isFalse);
    expect(enabled(tester), isTrue);

    harness.keys.failReads = false;
    await tester.tap(biometricButton());
    await settle(tester);
    expect(harness.app.isUnlocked, isTrue);
  });
}
