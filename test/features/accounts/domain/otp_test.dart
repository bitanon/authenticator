import 'dart:convert';

import 'package:authenticator/features/accounts/domain/account.dart';
import 'package:authenticator/features/accounts/domain/otp.dart';
import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:flutter_test/flutter_test.dart';

/// The RFC 4226 secret, "12345678901234567890", in base32.
const rfcSecret = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';

void main() {
  final rfcKey = utf8.encode('12345678901234567890');

  String hotp(int counter, {int digits = 6}) => Otp.code(
    kind: OtpKind.hotp,
    key: rfcKey,
    algorithm: 'SHA-1',
    digits: digits,
    counter: counter,
  );

  group('HOTP', () {
    test('matches RFC 4226, appendix D', () {
      const expected = [
        '755224',
        '287082',
        '359152',
        '969429',
        '338314',
        '254676',
        '287922',
        '162583',
        '399871',
        '520489',
      ];
      for (var counter = 0; counter < expected.length; counter++) {
        expect(hotp(counter), expected[counter], reason: 'counter $counter');
      }
    });

    test('keeps counters past 32 bits exact', () {
      // Computed with Node's crypto module.
      expect(hotp(8589934597), '065679');
      expect(hotp(Otp.maxCounter, digits: 8), '41891307');
    });
  });

  test('TOTP matches RFC 6238, appendix B', () {
    final keys = {
      'SHA-1': '12345678901234567890',
      'SHA-256': '12345678901234567890123456789012',
      'SHA-512':
          '1234567890123456789012345678901234567890123456789012345678901234',
    };
    const table = [
      (59, ['94287082', '46119246', '90693936']),
      (1111111109, ['07081804', '68084774', '25091201']),
      (1111111111, ['14050471', '67062674', '99943326']),
      (1234567890, ['89005924', '91819424', '93441116']),
      (2000000000, ['69279037', '90698825', '38618901']),
      (20000000000, ['65353130', '77737706', '47863826']),
    ];
    for (final (seconds, codes) in table) {
      final at = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
      for (final (index, algorithm) in Otp.algorithms.indexed) {
        final code = Otp.code(
          kind: OtpKind.totp,
          key: utf8.encode(keys[algorithm]!),
          algorithm: algorithm,
          digits: 8,
          counter: Otp.step(30, at: at),
        );
        expect(code, codes[index], reason: '$algorithm at $seconds');
      }
    }
  });

  test('Steam codes use the Steam alphabet', () {
    // Computed with Node's crypto module.
    final key = Otp.decodeSecret('STEAMGUARDTESTSECRETKEY2')!;
    String steam(int counter) => Otp.code(
      kind: OtpKind.steam,
      key: key,
      algorithm: 'SHA-1',
      digits: Otp.steamDigits,
      counter: counter,
    );
    expect(steam(56666666), '5NR8F');
    expect(steam(0), '5KRWK');
  });

  group('current and next', () {
    test('a HOTP account follows its counter', () {
      final account = OtpAuth.createAccount(
        kind: OtpKind.hotp,
        issuer: 'RFC',
        label: '4226',
        secret: rfcSecret,
      );
      expect(Otp.current(account), '755224');
      expect(Otp.next(account), '287082');
      final advanced = account.copyWith(counter: 1);
      expect(Otp.current(advanced), '287082');
      expect(Otp.next(advanced), '359152');
      // The first account keeps its own codes.
      expect(Otp.current(account), '755224');
    });

    test('a time-based account uses the current period', () {
      final account = OtpAuth.createAccount(
        kind: OtpKind.totp,
        issuer: 'RFC',
        label: '6238',
        secret: rfcSecret,
      );
      final step = Otp.step(30);
      expect(Otp.current(account), anyOf(hotp(step), hotp(step + 1)));
      expect(Otp.next(account), anyOf(hotp(step + 1), hotp(step + 2)));
    });
  });

  group('secrets', () {
    test('ignore case, spaces and padding', () {
      final bytes = Otp.decodeSecret('JBSWY3DPEHPK3PXP');
      expect(bytes, [72, 101, 108, 108, 111, 33, 0xDE, 0xAD, 0xBE, 0xEF]);
      expect(Otp.decodeSecret('jbsw y3dp ehpk 3pxp'), bytes);
      expect(Otp.decodeSecret('JBSWY3DPEHPK3PXP===='), bytes);
      expect(Otp.normalizeSecret(' jbsw\ty3dp= '), 'JBSWY3DP');
    });

    test('may leave out the padding of a short last block', () {
      expect(Otp.decodeSecret('mfrgg'), utf8.encode('abc'));
    });

    test('reject text that is not base32', () {
      for (final secret in ['', '   ', '====', '1234', 'ABC!', 'JBSW Y3D8']) {
        expect(Otp.decodeSecret(secret), isNull, reason: secret);
        expect(Otp.isValidSecret(secret), isFalse, reason: secret);
      }
    });

    test('ignore bits left over after the last byte, as other apps do', () {
      // "foob" is MZXW6YQ; the last character of MZXW6YR adds a stray bit.
      expect(Otp.decodeSecret('MZXW6YQ'), utf8.encode('foob'));
      expect(Otp.decodeSecret('MZXW6YR'), utf8.encode('foob'));
    });

    test('reject lengths no byte string has', () {
      for (final secret in ['A', 'AAA', 'AAAAAA', 'JBSWY3DPE']) {
        expect(Otp.decodeSecret(secret), isNull, reason: secret);
      }
      expect(
        validateSecret('JBSWY3DPE'),
        'This setup key looks incomplete. Check it and try again.',
      );
      expect(
        validateSecret('JBSW!'),
        'Use the letters A to Z and the digits 2 to 7 from the setup key',
      );
    });
  });

  test('format groups digits for reading', () {
    expect(Otp.format('123456'), '123 456');
    expect(Otp.format('1234567'), '123 4567');
    expect(Otp.format('12345678'), '1234 5678');
    expect(Otp.format('5NR8F'), '5NR8F');
  });

  test('step counts whole periods since the epoch', () {
    expect(Otp.step(30, at: DateTime.utc(1970, 1, 1, 0, 0, 59)), 1);
    expect(Otp.step(30, at: DateTime.utc(1970, 1, 1, 0, 1)), 2);
    expect(Otp.step(60, at: DateTime.utc(1970, 1, 1, 0, 1)), 1);
  });
}
