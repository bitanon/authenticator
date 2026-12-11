import 'dart:async';

import 'package:authenticator/vault/storage/secure_key_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('answerOrClose on Android', () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);

    /// The biometric prompt covering the app, then closing.
    void coverAndClose(WidgetTester tester) => tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    testWidgets('fails when the prompt closes with no answer', (tester) async {
      Object? error;
      unawaited(
        answerOrClose(
          () => Completer<String>().future,
        ).then<void>((_) {}, onError: (Object e) => error = e),
      );
      coverAndClose(tester);
      await tester.pump(promptAnswerGrace - const Duration(milliseconds: 1));
      expect(error, isNull);
      await tester.pump(const Duration(milliseconds: 1));
      expect(error, isA<PromptClosed>());
    }, variant: android);

    testWidgets('keeps an answer that follows the prompt closing', (
      tester,
    ) async {
      final answer = Completer<String>();
      String? value;
      unawaited(answerOrClose(() => answer.future).then((v) => value = v));
      coverAndClose(tester);
      await tester.pump(const Duration(milliseconds: 500));
      answer.complete('key');
      await tester.pump(promptAnswerGrace);
      expect(value, 'key');
    }, variant: android);

    testWidgets('waits while the prompt still covers the app', (tester) async {
      Object? error;
      unawaited(
        answerOrClose(
          () => Completer<String>().future,
        ).then<void>((_) {}, onError: (Object e) => error = e),
      );
      tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      await tester.pump(promptAnswerGrace * 3);
      expect(error, isNull);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(promptAnswerGrace);
      expect(error, isA<PromptClosed>());
    }, variant: android);

    testWidgets('passes on an error from the storage', (tester) async {
      Object? error;
      unawaited(
        answerOrClose<String>(
          () async => throw StateError('cancelled'),
        ).then<void>((_) {}, onError: (Object e) => error = e),
      );
      await tester.pump();
      expect(error, isA<StateError>());
    }, variant: android);
  });
}
