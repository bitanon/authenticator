import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/models/account.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/rules/account_merge.dart';
import 'package:flutter_test/flutter_test.dart';

/// An account whose ID comes from [qr], edited at [updatedAt].
Account _account(
  String qr, {
  String name = 'Example',
  OtpKind kind = OtpKind.totp,
  String secret = 'JBSWY3DPEHPK3PXP',
  String algorithm = 'SHA-1',
  int digits = 6,
  int period = 30,
  int counter = 0,
  int updatedAt = 0,
}) => OtpAuth.createAccount(
  kind: kind,
  issuer: name,
  label: name,
  secret: secret,
  algorithm: algorithm,
  digits: digits,
  period: period,
  counter: counter,
  qrContent: qr,
).copyWith(updatedAt: updatedAt);

void main() {
  test('newAccounts leaves out IDs, credentials and repeats it has', () {
    final local = _account('local');
    final sameId = _account('local', name: 'Renamed');
    final sameCredential = _account('elsewhere');
    final fresh = _account('fresh', digits: 8);
    final other = _account('other', digits: 7);
    final result = newAccounts(
      [local],
      [sameId, fresh, sameCredential, other, fresh, other],
    );
    expect(result, [fresh, other]);
  });

  test('heldAccountIds matches by ID or by credential', () {
    final local = _account('local');
    final sameId = _account('local', name: 'Renamed', digits: 8);
    final sameCredential = _account('elsewhere', name: 'Other');
    final fresh = _account('fresh', digits: 7);
    expect(heldAccountIds([local], [sameId, sameCredential, fresh]), {
      sameId.id,
      sameCredential.id,
    });
    expect(heldAccountIds([], [fresh]), isEmpty);
  });

  group('mergeVaultAccounts', () {
    test('keeps the newer edit and the local copy on a tie', () {
      final local = _account('a', name: 'Local', updatedAt: 5);
      final newer = _account('a', name: 'Newer', updatedAt: 6);
      final tie = _account('a', name: 'Tie', updatedAt: 5);
      expect(mergeVaultAccounts([local], [newer]).single.issuer, 'Newer');
      expect(mergeVaultAccounts([local], [tie]).single.issuer, 'Local');
    });

    test('keeps the higher HOTP counter', () {
      final local = _account(
        'h',
        kind: OtpKind.hotp,
        counter: 10,
        updatedAt: 2,
      );
      final older = _account(
        'h',
        kind: OtpKind.hotp,
        counter: 15,
        updatedAt: 1,
      );
      final merged = mergeVaultAccounts([local], [older]).single;
      expect((merged.counter, merged.updatedAt), (15, 2));
    });

    test('rejects the same ID with another credential', () {
      final local = _account('a');
      final forged = _account('a', digits: 8);
      expect(
        () => mergeVaultAccounts([local], [forged]),
        throwsA(AppError.unsupportedFile),
      );
    });

    test('a HOTP duplicate passes its higher counter on', () {
      final local = _account('a', kind: OtpKind.hotp, counter: 5);
      final twin = _account('b', kind: OtpKind.hotp, counter: 9);
      final duplicates = <Account>[];
      final merged = mergeVaultAccounts(
        [local],
        [twin],
        onDuplicate: duplicates.add,
      );
      expect(merged.single.id, local.id);
      expect(merged.single.counter, 9);
      expect(duplicates, [twin]);
    });

    test('adds incoming accounts that share a credential once', () {
      final first = _account('b');
      final second = _account('c');
      final duplicates = <Account>[];
      final merged = mergeVaultAccounts(
        const [],
        [first, second],
        onDuplicate: duplicates.add,
      );
      expect(merged, [first]);
      expect(duplicates, [second]);
      // And none of them when the vault holds it already.
      expect(
        mergeVaultAccounts([_account('a')], [first, second]),
        hasLength(1),
      );
    });

    test('reports a credential it already has under another ID', () {
      final local = _account('a');
      final twin = _account('b');
      final fresh = _account('c', digits: 8);
      final duplicates = <Account>[];
      final merged = mergeVaultAccounts(
        [local],
        [twin, fresh],
        onDuplicate: duplicates.add,
      );
      expect(merged, [local, fresh]);
      expect(duplicates, [twin]);
    });
  });
}
