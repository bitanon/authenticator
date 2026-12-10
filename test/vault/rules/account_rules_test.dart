import 'package:authenticator/models/account.dart';
import 'package:authenticator/vault/rules/account_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('cleanAccountName', () {
    test('turns control characters into spaces and trims', () {
      expect(cleanAccountName('  Git\tHub\n'), 'Git Hub');
    });

    test('drops marks that hide or reorder text', () {
      // A right-to-left override, a zero-width space and a byte order mark.
      expect(cleanAccountName('Pay\u202Epal\u200B\uFEFF'), 'Paypal');
    });

    test('keeps joiners that emoji and some scripts need', () {
      const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}';
      expect(cleanAccountName(family), family);
      expect(cleanAccountName('\u0645\u06CC\u200C\u062E'), isNot(''));
    });

    test('caps the length', () {
      final name = cleanAccountName('a' * (maxAccountNameLength + 10));
      expect(name.length, maxAccountNameLength);
    });
  });

  test('account IDs are the SHA-256 of the setup content, in hex', () {
    expect(
      accountIdFromQr(''),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
    final id = accountIdFromQr('otpauth://totp/x?secret=JBSWY3DPEHPK3PXP');
    expect(isAccountId(id), isTrue);
    expect(isAccountId(id.toUpperCase()), isFalse);
    expect(isAccountId(id.substring(1)), isFalse);
  });
}
