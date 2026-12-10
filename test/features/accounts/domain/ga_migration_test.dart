import 'dart:convert';
import 'dart:io';

import 'package:authenticator/features/accounts/domain/ga_migration.dart';
import 'package:authenticator/features/accounts/domain/otp.dart';
import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/features/accounts/domain/proto.dart';
import 'package:authenticator/vault/model/account.dart';
import 'package:authenticator/vault/model/otp_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hashlib/codecs.dart' show toBase32;

/// What is stored for [account], without its edit time.
Map<String, Object> _stored(Account account) =>
    account.toJson()..remove('updatedAt');

String _uri(List<int> payload) => Uri(
  scheme: 'otpauth-migration',
  host: 'offline',
  queryParameters: {'data': base64.encode(payload)},
).toString();

Account _make(OtpKind kind, {int digits = 6, int period = 30}) =>
    OtpAuth.createAccount(
      kind: kind,
      issuer: 'Example',
      label: '${kind.name} $digits $period',
      secret: 'JBSWY3DPEHPK3PXP',
      digits: digits,
      period: period,
    );

void main() {
  test('reads a code from another encoder', () {
    // Written with Node, with a ten-byte negative batch ID as Google writes.
    final line = File('test/fixtures/import/otpauth.txt')
        .readAsLinesSync()
        .firstWhere((line) => line.startsWith('otpauth-migration:'));
    final part = GoogleAuthMigration.parsePart(line)!;
    expect((part.index, part.total, part.skipped), (0, 1, 0));
    final [totp, hotp] = part.accounts;
    expect(totp.kind, OtpKind.totp);
    expect((totp.issuer, totp.label), ('Example', 'alice@example.com'));
    expect(totp.secret, 'JBSWY3DPEHPK3PXP');
    expect((totp.algorithm, totp.digits, totp.period), ('SHA-1', 6, 30));
    expect(hotp.kind, OtpKind.hotp);
    expect((hotp.issuer, hotp.label), ('Counter Co', 'bob'));
    expect((hotp.algorithm, hotp.digits, hotp.counter), ('SHA-256', 8, 42));
    expect(Otp.current(hotp), '47411693');
  });

  test('round-trips accounts, ten to a code', () {
    final accounts = [
      for (var i = 0; i < 23; i++)
        OtpAuth.createAccount(
          kind: i.isEven ? OtpKind.totp : OtpKind.hotp,
          issuer: 'Service $i',
          label: 'user:$i',
          secret: toBase32(utf8.encode('secret number $i'), padding: false),
          algorithm: OtpRules.algorithms[i % 3],
          digits: i % 4 == 0 ? 8 : 6,
          counter: i.isEven ? 0 : (1 << 40) + i,
        ),
    ];
    final (:codes, :skipped) = GoogleAuthMigration.encode(accounts);
    expect(skipped, isEmpty);
    final parts = [
      for (final code in codes) GoogleAuthMigration.parsePart(code)!,
    ];
    expect([for (final part in parts) part.index], [0, 1, 2]);
    expect([for (final part in parts) part.total], [3, 3, 3]);
    expect([for (final part in parts) part.accounts.length], [10, 10, 3]);
    expect(
      [for (final part in parts) ...part.accounts.map(_stored)],
      accounts.map(_stored).toList(),
    );
  });

  test('leaves out what Google Authenticator cannot hold', () {
    final steam = _make(OtpKind.steam);
    final slow = _make(OtpKind.totp, period: 60);
    final seven = _make(OtpKind.totp, digits: 7);
    final sevenHotp = _make(OtpKind.hotp, digits: 7);
    final fits = _make(OtpKind.totp);
    final result = GoogleAuthMigration.encode([
      steam,
      slow,
      fits,
      seven,
      sevenHotp,
    ]);
    expect(result.skipped, [steam, slow, seven, sevenHotp]);
    final part = GoogleAuthMigration.parsePart(result.codes.single)!;
    expect(part.accounts.single.id, fits.id);
    expect(GoogleAuthMigration.encode([steam]).codes, isEmpty);
  });

  test('reads a plus sign that was not escaped', () {
    // The secret puts the bytes FB EF BE on a three-byte boundary of the
    // payload, which base64 writes as "++++".
    final secret = [0, 0, 0xFB, 0xEF, 0xBE, 1, 2, 3, 4, 5];
    final otp = ProtoWriter()
      ..bytes(1, secret)
      ..string(2, 'plus')
      ..varint(6, 2);
    final payload = (ProtoWriter()..bytes(1, otp.takeBytes())).takeBytes();
    final data = base64.encode(payload);
    expect(data, contains('++++'));
    final part = GoogleAuthMigration.parsePart(
      'otpauth-migration://offline?data=$data',
    )!;
    expect(part.accounts.single.secret, toBase32(secret, padding: false));
  });

  test('counts entries it cannot use', () {
    final md5 = ProtoWriter()
      ..bytes(1, [1, 2, 3, 4, 5])
      ..varint(4, 4);
    final empty = ProtoWriter()..string(2, 'no secret');
    final payload =
        (ProtoWriter()
              ..bytes(1, md5.takeBytes())
              ..bytes(1, empty.takeBytes()))
            .takeBytes();
    final part = GoogleAuthMigration.parsePart(_uri(payload))!;
    expect(part.accounts, isEmpty);
    expect(part.skipped, 2);
  });

  test('rejects other content and broken payloads', () {
    final rejected = [
      'otpauth://totp/x?secret=JBSWY3DPEHPK3PXP',
      'otpauth-migration://offline',
      'otpauth-migration://offline?data=',
      'otpauth-migration://offline?data=%%%',
      'otpauth-migration://offline?data=@@@@',
      'otpauth-migration://offline?data=%FF',
      // A field longer than the payload.
      _uri([0x0A, 0x05, 0x01]),
      // Part 2 of a batch of 1.
      _uri([0x18, 0x01, 0x20, 0x01]),
      // Wire type 7 doesn't exist.
      _uri([0x0F]),
      // A varint that never ends.
      _uri(List.filled(11, 0xFF)),
      // A length so large that adding it to the position overflows.
      'otpauth-migration://offline?data=Cv//////////fw==',
    ];
    for (final raw in rejected) {
      expect(GoogleAuthMigration.parsePart(raw), isNull, reason: raw);
    }
  });
}
