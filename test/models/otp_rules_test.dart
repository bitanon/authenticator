import 'dart:convert';

import 'package:authenticator/models/otp_rules.dart';
import 'package:authenticator/vault/rules/account_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('secrets', () {
    test('ignore case, spaces and padding', () {
      final bytes = OtpRules.decodeSecret('JBSWY3DPEHPK3PXP');
      expect(bytes, [72, 101, 108, 108, 111, 33, 0xDE, 0xAD, 0xBE, 0xEF]);
      expect(OtpRules.decodeSecret('jbsw y3dp ehpk 3pxp'), bytes);
      expect(OtpRules.decodeSecret('JBSWY3DPEHPK3PXP===='), bytes);
      expect(OtpRules.normalizeSecret(' jbsw\ty3dp= '), 'JBSWY3DP');
    });

    test('may leave out the padding of a short last block', () {
      expect(OtpRules.decodeSecret('mfrgg'), utf8.encode('abc'));
    });

    test('reject text that is not base32', () {
      for (final secret in ['', '   ', '====', '1234', 'ABC!', 'JBSW Y3D8']) {
        expect(OtpRules.decodeSecret(secret), isNull, reason: secret);
        expect(OtpRules.isValidSecret(secret), isFalse, reason: secret);
      }
    });

    test('ignore bits left over after the last byte, as other apps do', () {
      // "foob" is MZXW6YQ; the last character of MZXW6YR adds a stray bit.
      expect(OtpRules.decodeSecret('MZXW6YQ'), utf8.encode('foob'));
      expect(OtpRules.decodeSecret('MZXW6YR'), utf8.encode('foob'));
    });

    test('reject lengths no byte string has', () {
      for (final secret in ['A', 'AAA', 'AAAAAA', 'JBSWY3DPE']) {
        expect(OtpRules.decodeSecret(secret), isNull, reason: secret);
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
}
