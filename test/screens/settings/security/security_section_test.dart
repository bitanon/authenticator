import 'package:authenticator/screens/settings/security/security_section.dart';
import 'package:authenticator/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/widget_harness.dart';

void main() {
  startHeartbeat();

  testWidgets('choosing the current auto-lock again closes the prompt', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    await runReal(tester, harness.setUp);
    await pumpScreen(
      tester,
      const Scaffold(body: SingleChildScrollView(child: SecuritySection())),
      harness: harness,
    );
    final current = harness.app.settings.lockAfter;
    await tester.tap(find.text('Auto-lock'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(RadioListTile<Duration>, spokenDuration(current)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RadioListTile<Duration>), findsNothing);
    expect(harness.app.settings.lockAfter, current);
  });
}
