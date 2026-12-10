import 'package:authenticator/logic/accounts/ga_migration.dart';
import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/logic/import/qr_content.dart';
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
}
