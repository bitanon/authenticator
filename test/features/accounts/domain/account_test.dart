import 'dart:convert';

import 'package:authenticator/features/accounts/domain/account.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Color;

Account _account({
  String issuer = 'Issuer',
  String label = 'label',
  OtpKind kind = OtpKind.totp,
  String secret = 'JBSWY3DPEHPK3PXP',
  String algorithm = 'SHA-1',
  int digits = 6,
  int period = 30,
  int counter = 0,
  bool pinned = false,
  int updatedAt = 0,
  String? id,
}) => Account(
  id: id ?? accountIdFromQr('$issuer:$label'),
  issuer: issuer,
  label: label,
  secret: secret,
  color: const Color(0xFF123456),
  kind: kind,
  algorithm: algorithm,
  digits: digits,
  period: period,
  counter: counter,
  pinned: pinned,
  updatedAt: updatedAt,
);

void main() {
  group('JSON', () {
    test('round-trips every field', () {
      final account = _account(
        kind: OtpKind.hotp,
        algorithm: 'SHA-512',
        digits: 8,
        counter: 7,
        pinned: true,
        updatedAt: 1700000000000,
      );
      final read = Account.tryFromJson(
        jsonDecode(jsonEncode(account.toJson())),
      );
      expect(read?.toJson(), account.toJson());
    });

    test('needs every field with its type', () {
      final json = _account().toJson();
      expect(Account.tryFromJson(json), isNotNull);
      for (final key in json.keys) {
        expect(
          Account.tryFromJson({...json}..remove(key)),
          isNull,
          reason: key,
        );
      }
      expect(Account.tryFromJson({...json, 'digits': '6'}), isNull);
      expect(Account.tryFromJson({...json, 'kind': 'motp'}), isNull);
      expect(Account.tryFromJson('not a map'), isNull);
    });
  });

  test('isUsable checks the settings of each kind', () {
    expect(_account().isUsable, isTrue);
    expect(_account(kind: OtpKind.hotp, counter: 9).isUsable, isTrue);
    expect(_account(kind: OtpKind.steam, digits: 5).isUsable, isTrue);
    final unusable = {
      'ID': _account(id: 'abc'),
      'secret': _account(secret: '1234'),
      'edit time': _account(updatedAt: -1),
      'TOTP counter': _account(counter: 1),
      'TOTP digits': _account(digits: 9),
      'TOTP period': _account(period: 0),
      'long period': _account(period: 86401),
      'algorithm': _account(algorithm: 'MD5'),
      'HOTP period': _account(kind: OtpKind.hotp, period: 60),
      'HOTP counter': _account(kind: OtpKind.hotp, counter: -1),
      'Steam digits': _account(kind: OtpKind.steam),
      'Steam algorithm': _account(
        kind: OtpKind.steam,
        digits: 5,
        algorithm: 'SHA-256',
      ),
    };
    unusable.forEach((reason, account) {
      expect(account.isUsable, isFalse, reason: reason);
    });
  });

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

  group('filterAccounts', () {
    final all = [
      _account(issuer: 'GitHub', label: 'alice'),
      _account(issuer: 'GitLab', label: 'carol'),
      _account(issuer: 'Google', label: 'bob', pinned: true),
      _account(issuer: 'Amazon', label: 'dave', pinned: true),
      _account(issuer: 'Lab Corp', label: 'erin'),
    ];
    List<String> issuers(String query) => [
      for (final account in filterAccounts(all, query)) account.issuer,
    ];

    test('lists pinned accounts first, then A to Z', () {
      expect(issuers(''), ['Amazon', 'Google', 'GitHub', 'GitLab', 'Lab Corp']);
    });

    test('puts word prefixes before other substrings', () {
      expect(issuers('lab'), ['Lab Corp', 'GitLab']);
    });

    test('puts pinned accounts first within a rank', () {
      expect(issuers('g'), ['Google', 'GitHub', 'GitLab']);
    });

    test('finds a near match last', () {
      expect(issuers('gihtub'), ['GitHub']);
      expect(issuers('carl'), ['GitLab']);
      expect(issuers('zzzz'), isEmpty);
    });
  });
}
