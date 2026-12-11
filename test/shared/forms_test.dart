import 'package:authenticator/shared/forms.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/widget_harness.dart';

void main() {
  startHeartbeat();

  testWidgets('typing in a form counts as activity for auto-lock', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    await runReal(tester, harness.setUp);
    await pumpScreen(
      tester,
      Scaffold(
        body: AppForm(onSubmit: () async {}, child: TextFormField()),
      ),
      harness: harness,
    );
    final autoLock = harness.app.session.autoLock;
    final before = autoLock.deadline!;
    harness.clock.advance(const Duration(seconds: 20));
    await tester.enterText(find.byType(TextFormField), 'GitHub');
    expect(autoLock.deadline, before.add(const Duration(seconds: 20)));
  });
}
