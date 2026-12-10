import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/logic/import/import_marks.dart';
import 'package:authenticator/models/account_credential.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  test('marks found accounts against the vault they would join', () {
    final held = testAccount(1);
    final deleted = testAccount(2);
    final vault = testVault(
      'v',
      accounts: [held],
      deleted: {accountCredentialFingerprint(deleted)},
    ).contents;
    final fresh = testAccount(3);
    // The same credential as account 3, found again lower in the list.
    final repeat = OtpAuth.createAccount(
      kind: fresh.kind,
      issuer: fresh.issuer,
      label: fresh.label,
      secret: fresh.secret,
      qrContent: 'found again',
    );
    final marks = importMarks(vault, [held, deleted, fresh, repeat]);

    expect(marks.held, {held.id, repeat.id});
    expect(marks.repeats, {repeat.id});
    expect(marks.deleted, {deleted.id});
    expect(marks.chosen, {fresh.id});
  });

  test('ticks everything for an empty vault', () {
    final found = [testAccount(1), testAccount(2)];
    final marks = importMarks(testVault('v').contents, found);
    expect(marks.chosen, {for (final account in found) account.id});
    expect([...marks.held, ...marks.repeats, ...marks.deleted], isEmpty);
  });
}
