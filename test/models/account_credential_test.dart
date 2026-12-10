import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/models/account.dart';
import 'package:authenticator/models/account_credential.dart';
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
}
