import 'package:authenticator/features/unlock/presentation/credential_prompt.dart';
import 'package:authenticator/features/unlock/presentation/new_passphrase_fields.dart';
import 'package:authenticator/shared/forms.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/widget_harness.dart';

void main() {
  startHeartbeat();

  testWidgets('a passphrase field keeps other apps out', (tester) async {
    final harness = await loadHarness(tester);
    final controller = TextEditingController(text: 'Correct horse 1!');
    addTearDown(controller.dispose);
    await pumpScreen(
      tester,
      Scaffold(
        body: AppForm(
          onSubmit: () async {},
          child: PassphraseField(controller: controller),
        ),
      ),
      harness: harness,
    );
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.obscureText, isTrue);
    expect(field.autofillHints, isNull);
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
    expect(field.enableIMEPersonalizedLearning, isFalse);

    // Shown and selected, the text still offers no Copy or Cut.
    await tester.tap(find.byTooltip('Show'));
    await tester.pump();
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
    await tester.pump();
    final state = tester.state<EditableTextState>(find.byType(EditableText));
    final menu =
        tester
                .widget<EditableText>(find.byType(EditableText))
                .contextMenuBuilder!(state.context, state)
            as AdaptiveTextSelectionToolbar;
    final types = [for (final item in menu.buttonItems!) item.type];
    expect(types, isNot(contains(ContextMenuButtonType.copy)));
    expect(types, isNot(contains(ContextMenuButtonType.cut)));
  });

  testWidgets('a new passphrase submits only with its button', (
    tester,
  ) async {
    final harness = await loadHarness(tester);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var submitted = 0;
    await pumpScreen(
      tester,
      Scaffold(
        body: AppForm(
          onSubmit: () async => submitted++,
          child: Column(
            children: [
              NewPassphraseFields(controller: controller, autofocus: true),
              const SubmitButton('Create vault'),
            ],
          ),
        ),
      ),
      harness: harness,
    );
    await tester.enterText(find.byType(EditableText), 'Correct horse 1!');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(submitted, 0);
    await tester.tap(find.text('Create vault'));
    await tester.pump();
    expect(submitted, 1);
  });
}
