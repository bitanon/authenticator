import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/features/accounts/presentation/detail/account_details_table.dart';
import 'package:authenticator/shared/theme/app_theme.dart';
import 'package:authenticator/shared/widgets/copy_text.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a one-time code uses the normal Android clipboard', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
        return null;
      },
    );
    expect(
      await copyText(
        tester.element(find.byType(Scaffold)),
        const AppTheme(),
        '012345',
        'Code copied',
        sensitive: false,
      ),
      isTrue,
    );
    expect(copied, '012345');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('narrow details table aligns values and wraps the full key', (
    tester,
  ) async {
    final secret = 'JBSWY3DP' * 16;
    final account = OtpAuth.parse('otpauth://totp/Test?secret=$secret')!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 280,
              child: AccountDetailsTable(
                account: account,
                theme: const AppTheme(),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text(secret), findsNothing);
    String? copiedText;
    var systemConfirms = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.bitanon.authenticator/clipboard'),
      (call) async {
        expect(call.method, 'copySensitive');
        copiedText = call.arguments as String;
        return systemConfirms;
      },
    );
    await tester.tap(find.text('Reveal'));
    await tester.pump();
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(copiedText, secret);
    final toast = tester.renderObject<RenderParagraph>(
      find.text('Secret key copied'),
    );
    expect(toast.text.style?.decoration, isNot(TextDecoration.underline));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    systemConfirms = true;
    copiedText = null;
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(copiedText, secret);
    expect(find.text('Secret key copied'), findsNothing);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.bitanon.authenticator/clipboard'),
      (_) async => throw MissingPluginException(),
    );
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Copy unavailable in this app build'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    final keyText = find.text(secret);
    final x = tester.getTopLeft(keyText).dx;
    for (final value in ['Time-based (TOTP)', account.algorithm, '6', '30s']) {
      expect(tester.getTopLeft(find.text(value)).dx, x);
    }
    final paragraph = tester.renderObject<RenderParagraph>(keyText);
    final last = paragraph
        .getBoxesForSelection(
          TextSelection(
            baseOffset: secret.length - 1,
            extentOffset: secret.length,
          ),
        )
        .single;
    expect(last.top, greaterThan(0));
    expect(last.bottom, lessThanOrEqualTo(paragraph.size.height + 1));
    expect(last.right, lessThanOrEqualTo(paragraph.size.width + 1));
    await tester.tap(find.text('Hide'));
    await tester.pump();
    expect(keyText, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
