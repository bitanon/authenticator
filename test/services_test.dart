import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/features/accounts/domain/totp.dart';
import 'package:authenticator/features/accounts/domain/totp_cache.dart';
import 'package:authenticator/features/vault/data/vault_crypto.dart';

void main() {
  test('version 1 vault opens against an independent AES-GCM fixture', () {
    // PBKDF2-SHA256 and AES-256-GCM generated with Node's crypto module.
    const fixture =
        'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGyEyw1v4LOg5BwJEglfe1dXFEo/jyJF/SY3kx1gFToHsemqaODtFhxJR95s=';
    expect(
      VaultCrypto.decryptWithPin(fixture, '123456').json,
      '{"version":1,"accounts":[]}',
    );
  });
  test('base32 secret decodes to the RFC 6238 test key', () {
    // "GEZD..." is base32 of ASCII "12345678901234567890".
    final bytes = Totp.decodeSecret('GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ');
    expect(bytes, isNotNull);
    expect(utf8.decode(bytes!), '12345678901234567890');
  });

  test('invalid secrets are rejected', () {
    expect(Totp.isValidSecret('not base 32 !!!'), isFalse);
    expect(Totp.isValidSecret('JBSWY3DPEHPK3PXP'), isTrue);
  });

  test('the next code becomes current at the account period boundary', () {
    final account = OtpAuth.parse(
      'otpauth://totp/Test?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&period=60',
    )!;
    ({String current, String next}) codesAt(int seconds) => Totp.detailCodes(
      account,
      at: DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
    );
    expect(codesAt(59), (current: '755224', next: '287082'));
    expect(codesAt(60), (current: '287082', next: '359152'));
  });

  test('ticks and rollover reuse generated codes until inputs change', () {
    final cache = TotpCache();
    var generations = 0;
    String read(
      int counter, {
      String secret = 'key',
      int period = 30,
      int digits = 6,
      String algorithm = 'SHA-1',
    }) => cache.read(
      secret: secret,
      period: period,
      digits: digits,
      algorithm: algorithm,
      counter: counter,
      generate: () => (++generations).toString(),
    );
    for (var tick = 0; tick < 10; tick++) {
      expect(read(0), '1');
      expect(read(1), '2');
    }
    expect(read(1), '2');
    expect(read(2), '3');
    expect(read(2, secret: 'edited'), '4');
    expect(read(2, period: 60), '5');
    expect(read(2, digits: 8), '6');
    expect(read(2, algorithm: 'SHA256'), '7');
  });

  test('code formatting groups digits', () {
    expect(Totp.format('123456'), '123 456');
    expect(Totp.format('12345678'), '1234 5678');
  });

  test('vault encrypt/decrypt round-trips with the right PIN', () {
    const json = '{"version":1,"accounts":[]}';
    final blob = VaultCrypto.encryptWithPin(json, '135790');
    final out = VaultCrypto.decryptWithPin(blob, '135790');
    expect(out.json, json);
  });

  test('wrong PIN fails to decrypt (GCM tag mismatch)', () {
    final blob = VaultCrypto.encryptWithPin('secret-data', '135790');
    expect(() => VaultCrypto.decryptWithPin(blob, '000000'), throwsA(anything));
  });

  test('otpauth URI parses into an account', () {
    final a = OtpAuth.parse(
      'otpauth://totp/GitHub:alex?secret=JBSWY3DPEHPK3PXP&issuer=GitHub&digits=6&period=30',
    );
    expect(a, isNotNull);
    expect(a!.issuer, 'GitHub');
    expect(a.label, 'alex');
    expect(a.secret, 'JBSWY3DPEHPK3PXP');
    expect(a.digits, 6);
    expect(a.period, 30);
  });
}
