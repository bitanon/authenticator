import 'package:authenticator/logic/accounts/ga_migration.dart';
import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/logic/import/qr_content.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/rules/account_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  test('a setup link holds one account', () {
    final account = testAccount(1);
    final content = readQrContent(OtpAuth.setupUri(account).toString())!;
    expect(content.accounts.single.secret, account.secret);
    expect((content.skipped, content.part, content.total), (0, 0, 1));
  });

  test('a transfer code holds its accounts and says which part it is', () {
    final codes = GoogleAuthMigration.encode([
      testAccount(1),
      testAccount(2),
    ]).codes;
    final content = readQrContent(codes.single)!;
    expect(content.accounts, hasLength(2));
    expect((content.part, content.total), (0, 1));
  });

  test('anything else holds nothing', () {
    expect(readQrContent('https://example.com'), isNull);
    expect(readQrContent(''), isNull);
  });

  test('the first usable code in an image is used', () {
    final account = testAccount(1);
    final link = OtpAuth.setupUri(account).toString();
    final content = firstQrContent(['https://example.com', link])!;
    expect(content.accounts.single.secret, account.secret);
    expect(firstQrContent(['https://example.com']), isNull);
    expect(firstQrContent(const []), isNull);
  });

  group('pasted setup links', () {
    String link(int i) => OtpAuth.setupUri(testAccount(i)).toString();

    test('read one link to a line, ignoring other text', () {
      final links = readSetupLinks(
        '  ${link(1)}  \r\nsome note\n\n${link(2).replaceFirst('otpauth', 'OtpAuth')}',
      );
      expect(links.accounts, hasLength(2));
      expect(links.accounts.first.secret, testAccount(1).secret);
      expect((links.skipped, links.parts, links.total), (0, 0, 1));
    });

    test('count links that hold no usable account', () {
      final links = readSetupLinks('${link(1)}\notpauth://totp/Broken');
      expect(links.accounts, hasLength(1));
      expect(links.skipped, 1);
    });

    test('say how many parts of a transfer export were pasted', () {
      final accounts = [for (var i = 0; i < 25; i++) testAccount(i)];
      final codes = GoogleAuthMigration.encode(accounts).codes;
      expect(codes, hasLength(3));
      final some = readSetupLinks('${codes[0]}\n${codes[2]}');
      expect(some.accounts, hasLength(15));
      expect((some.parts, some.total), (2, 3));
      final all = readSetupLinks(codes.join('\n'));
      expect(all.accounts, hasLength(25));
      expect((all.parts, all.total), (3, 3));
    });

    test('text without a link is refused', () {
      expect(
        () => readSetupLinks('https://example.com\nJBSWY3DPEHPK3PXP'),
        throwsA(same(AppError.noSetupLink)),
      );
      expect(() => readSetupLinks(''), throwsA(same(AppError.noSetupLink)));
    });

    test('links with nothing usable are refused', () {
      expect(
        () => readSetupLinks('otpauth://totp/Broken\notpauth-migration://x'),
        throwsA(same(AppError.unusableLinks)),
      );
    });

    test('more links than one import may add are refused', () {
      final text = [for (var i = 0; i <= maxImportAccounts; i++) link(i)];
      expect(
        () => readSetupLinks(text.join('\n')),
        throwsA(same(AppError.tooManyAccounts)),
      );
    });
  });
}
