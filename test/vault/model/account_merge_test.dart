import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:authenticator/vault/model/account.dart';
import 'package:authenticator/vault/model/account_merge.dart';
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
  group('accountCredentialFingerprint', () {
    final base = _account('a');
    final fingerprint = accountCredentialFingerprint(base);

    test('is stable, since vaults store it', () {
      // SHA-256 of ["totp","SGVsbG8h3q2+7w==","SHA-1",6,30], from Node.
      expect(
        fingerprint,
        '5c69030aa05e3866b6518aa9062dad0f1235f80a5069a341fe82e1291e4da92c',
      );
    });

    test('ignores names, the pin, the counter and the edit time', () {
      final edited = base.copyWith(
        issuer: 'Other',
        label: 'other',
        pinned: true,
        updatedAt: 99,
      );
      expect(accountCredentialFingerprint(edited), fingerprint);
      final hotp = _account('h', kind: OtpKind.hotp, counter: 1);
      expect(
        accountCredentialFingerprint(hotp.copyWith(counter: 500)),
        accountCredentialFingerprint(hotp),
      );
    });

    test('reads the secret as bytes', () {
      final spaced = Account(
        id: base.id,
        issuer: base.issuer,
        label: base.label,
        secret: 'jbsw y3dp ehpk 3pxp',
        color: base.color,
      );
      expect(accountCredentialFingerprint(spaced), fingerprint);
    });

    test('changes with any part of the credential', () {
      final others = [
        _account('a', secret: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ'),
        _account('a', algorithm: 'SHA-256'),
        _account('a', digits: 8),
        _account('a', period: 60),
        _account('a', kind: OtpKind.hotp),
        _account('a', kind: OtpKind.steam),
      ];
      final prints = {fingerprint, ...others.map(accountCredentialFingerprint)};
      expect(prints, hasLength(others.length + 1));
    });
  });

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
