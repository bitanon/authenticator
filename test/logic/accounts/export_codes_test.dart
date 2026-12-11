import 'package:authenticator/logic/accounts/export_codes.dart';
import 'package:authenticator/models/account.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  test('one account exports as its setup link', () {
    final export = exportCodes([testAccount(1)]);
    expect(export.codes.single, startsWith('otpauth://totp/'));
    expect(export.skipped, 0);
  });

  test('several export as transfer codes, without Steam accounts', () {
    final export = exportCodes([
      testAccount(1),
      testAccount(2),
      testAccount(3, kind: OtpKind.steam),
    ]);
    expect(export.codes, isNotEmpty);
    expect(export.codes, everyElement(startsWith('otpauth-migration://')));
    expect(export.skipped, 1);
  });

  test('accounts no transfer code can hold give no codes', () {
    final steam = [
      testAccount(1, kind: OtpKind.steam),
      testAccount(2, kind: OtpKind.steam),
    ];
    expect(hasExportCodes(steam), isFalse);
    expect(exportCodes(steam).codes, isEmpty);
    expect(hasExportCodes(steam.take(1).toList()), isTrue);
    expect(hasExportCodes([...steam, testAccount(3)]), isTrue);
  });
}
