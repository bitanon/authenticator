import 'dart:convert';
import 'dart:io';

import 'package:authenticator/logic/import/account_file.dart';
import 'package:authenticator/models/account.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/rules/account_merge.dart';
import 'package:authenticator/vault/rules/account_rules.dart';
import 'package:flutter_test/flutter_test.dart';

// The fixtures were written with Node's crypto module, so the encrypted ones
// check this code against another implementation of each app's scheme.
String _fixture(String name) =>
    File('test/fixtures/import/$name').readAsStringSync();

/// Each account as (kind, issuer, label, settings).
List<(OtpKind, String, String, String)> _summary(AccountFile file) => [
  for (final a in file.accounts)
    (
      a.kind,
      a.issuer,
      a.label,
      '${a.algorithm} ${a.digits} ${a.period} '
          '${a.counter}${a.pinned ? ' pinned' : ''}',
    ),
];

const _aegis = [
  (OtpKind.totp, 'Example', 'alice@example.com', 'SHA-1 6 30 0 pinned'),
  (OtpKind.hotp, 'Counter Co', 'bob', 'SHA-1 6 30 7'),
  (OtpKind.steam, 'Steam', 'gamer', 'SHA-1 5 30 0'),
];

const _twoFas = [
  (OtpKind.totp, 'Example', 'alice@example.com', 'SHA-1 6 30 0'),
  (OtpKind.hotp, 'Counter Co', 'bob', 'SHA-256 8 30 3'),
  (OtpKind.steam, 'Steam', 'gamer', 'SHA-1 5 30 0'),
];

Matcher _throws(AppError error) => throwsA(same(error));

void main() {
  group('Aegis', () {
    test('reads a plain export and skips mOTP', () async {
      final file = await parseAccountFile(_fixture('aegis_plain.json'));
      expect(_summary(file), _aegis);
      expect((file.skipped, file.encrypted), (1, false));
    });

    test('asks for the password of an encrypted export', () {
      expect(
        parseAccountFile(_fixture('aegis_encrypted.json')),
        _throws(AppError.needsPassword),
      );
    });

    test('refuses a wrong password', () {
      expect(
        parseAccountFile(_fixture('aegis_encrypted.json'), password: 'nope'),
        _throws(AppError.wrongCredential),
      );
    });

    test('opens an encrypted export', () async {
      final file = await parseAccountFile(
        _fixture('aegis_encrypted.json'),
        password: 'test',
      );
      expect(_summary(file), _aegis);
      expect((file.skipped, file.encrypted), (1, true));
    });

    test('refuses scrypt settings that would exhaust memory', () {
      for (final (n, r, p) in [
        (1 << 20, 8, 1),
        // 128 * r * n overflows to a small number on 64 bits.
        (2, 4683743612465315840, 2),
        (1 << 15, 8, 5),
        (3, 8, 1),
      ]) {
        final json = jsonDecode(_fixture('aegis_encrypted.json')) as Map;
        final slots = (json['header'] as Map)['slots'] as List;
        (slots[1] as Map)
          ..['n'] = n
          ..['r'] = r
          ..['p'] = p;
        expect(
          parseAccountFile(jsonEncode(json), password: 'test'),
          _throws(AppError.unsupportedFile),
          reason: '$n $r $p',
        );
      }
    });

    test('refuses a file with many password slots', () {
      final json = jsonDecode(_fixture('aegis_encrypted.json')) as Map;
      final header = json['header'] as Map;
      final slot = (header['slots'] as List)[1];
      header['slots'] = List.filled(5, slot);
      expect(
        parseAccountFile(jsonEncode(json), password: 'test'),
        _throws(AppError.unsupportedFile),
      );
    });
  });

  group('2FAS', () {
    test('reads a plain backup and skips a bad secret', () async {
      final file = await parseAccountFile(_fixture('two_fas_plain.json'));
      expect(_summary(file), _twoFas);
      expect((file.skipped, file.encrypted), (1, false));
    });

    test('asks for the password of an encrypted backup', () {
      expect(
        parseAccountFile(_fixture('two_fas_encrypted.json')),
        _throws(AppError.needsPassword),
      );
    });

    test('refuses a wrong password', () {
      expect(
        parseAccountFile(_fixture('two_fas_encrypted.json'), password: 'x'),
        _throws(AppError.wrongCredential),
      );
    });

    test('opens an encrypted backup', () async {
      final file = await parseAccountFile(
        _fixture('two_fas_encrypted.json'),
        password: 'test',
      );
      expect(_summary(file), _twoFas);
      expect((file.skipped, file.encrypted), (1, true));
    });
  });

  test('Bitwarden: reads only the codes', () async {
    final file = await parseAccountFile(_fixture('bitwarden.json'));
    expect(_summary(file), [
      (OtpKind.totp, 'Example', 'alice@example.com', 'SHA-1 6 30 0'),
      (OtpKind.steam, 'Steam', 'gamer', 'SHA-1 5 30 0'),
      (OtpKind.totp, 'Uri Co', 'carol', 'SHA-512 8 60 0'),
    ]);
    expect(file.skipped, 0);
    final stored = jsonEncode([for (final a in file.accounts) a.toJson()]);
    expect(stored, isNot(contains('not-a-real-password')));
  });

  test('Bitwarden: refuses an encrypted export', () {
    expect(
      parseAccountFile('{"encrypted": true, "items": []}'),
      _throws(AppError.unsupportedFile),
    );
  });

  test('andOTP: splits old names and reads every kind', () async {
    final file = await parseAccountFile(_fixture('and_otp.json'));
    expect(_summary(file), [
      (OtpKind.totp, 'Example', 'alice@example.com', 'SHA-1 6 30 0'),
      (OtpKind.hotp, 'Counter Co', 'bob', 'SHA-1 6 30 5'),
      (OtpKind.totp, 'Old Co', 'erin', 'SHA-1 6 30 0'),
      (OtpKind.steam, 'Steam', 'gamer', 'SHA-1 5 30 0'),
    ]);
  });

  test('otpauth lines: reads setup and transfer URIs', () async {
    final file = await parseAccountFile(_fixture('otpauth.txt'));
    expect(_summary(file), [
      (OtpKind.totp, 'Example', 'alice@example.com', 'SHA-1 6 30 0'),
      (OtpKind.hotp, 'Counter Co', 'bob', 'SHA-1 6 30 9'),
      (OtpKind.steam, 'Steam', 'gamer', 'SHA-1 5 30 0'),
      (OtpKind.totp, 'Example', 'alice@example.com', 'SHA-1 6 30 0'),
      (OtpKind.hotp, 'Counter Co', 'bob', 'SHA-256 8 30 42'),
    ]);
    expect(file.skipped, 1);
    // The transfer URI repeats the first account under another ID.
    expect(newAccounts(const [], file.accounts), hasLength(4));
  });

  test('ignores a byte order mark', () async {
    final file = await parseAccountFile('\uFEFF${_fixture('and_otp.json')}');
    expect(file.accounts, hasLength(4));
  });

  test('refuses files it cannot read', () {
    for (final text in [
      '',
      'hello world',
      '{',
      '{"foo": 1}',
      '"text"',
      '{"db": 5}',
      '{"db": "c2VhbGVk", "header": {}}',
      '{"schemaVersion": 4, "services": "x"}',
      '{"schemaVersion": 4, "servicesEncrypted": "a:b"}',
    ]) {
      expect(
        parseAccountFile(text, password: 'test'),
        _throws(AppError.unsupportedFile),
        reason: text,
      );
    }
  });

  test('refuses more accounts than one import may add', () {
    final line = 'otpauth://totp/a?secret=JBSWY3DPEHPK3PXP';
    final lines = List.filled(maxImportAccounts + 1, line).join('\n');
    expect(parseAccountFile(lines), _throws(AppError.tooManyAccounts));
    final andOtp = jsonEncode(
      List.filled(maxImportAccounts + 1, <String, Object>{}),
    );
    expect(parseAccountFile(andOtp), _throws(AppError.tooManyAccounts));
  });

  test('refuses files past the size limit', () {
    final text = 'x' * (maxAccountFileLength + 1);
    expect(parseAccountFile(text), _throws(AppError.tooLarge));
  });
}
