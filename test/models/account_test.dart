import 'dart:convert';

import 'package:authenticator/models/account.dart';
import 'package:authenticator/vault/rules/account_rules.dart';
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
}
