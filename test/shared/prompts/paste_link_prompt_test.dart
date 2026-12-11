import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/logic/state/app_pages.dart';
import 'package:authenticator/logic/state/shell_state.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/shared/prompts/paste_link_prompt.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/harness.dart';
import '../../support/widget_harness.dart';

void main() {
  startHeartbeat();

  /// Opens the prompt and returns the shell that its review page opens in.
  Future<ShellState> openPrompt(WidgetTester tester) async {
    final harness = await loadHarness(tester);
    final shell = ShellState();
    addTearDown(shell.dispose);
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => pasteSetupLinks(context),
            child: const Text('Open'),
          ),
        ),
      ),
      harness: harness,
      shell: shell,
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return shell;
  }

  Future<void> submit(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.widgetWithText(FilledButton, 'Review accounts'));
    await tester.pumpAndSettle();
  }

  testWidgets('opens the review list with the pasted accounts', (
    tester,
  ) async {
    final shell = await openPrompt(tester);
    final links = [
      for (final n in [1, 2]) OtpAuth.setupUri(testAccount(n)).toString(),
    ];
    await submit(tester, links.join('\n'));
    final review = shell.pages.whereType<ReviewPage>().single;
    expect(review.found.map((a) => a.issuer), ['Issuer 1', 'Issuer 2']);
    expect(review.source, 'From a setup link');
    expect(review.notice, isNull);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('explains text with no setup link and stays open', (
    tester,
  ) async {
    final shell = await openPrompt(tester);
    await submit(tester, 'https://example.com');
    expect(find.text(AppError.noSetupLink.message), findsOneWidget);
    expect(shell.pages.whereType<ReviewPage>(), isEmpty);
  });
}
