import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:authenticator/features/accounts/domain/ga_migration.dart';
import 'package:authenticator/features/accounts/domain/import/account_file.dart';
import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/harness.dart';
import '../../../../support/mutations.dart';

// Damaged and crafted files must either read or fail with a message the
// user can act on, never with a crash.
void main() {
  const fixtures = [
    'aegis_plain.json',
    'aegis_encrypted.json',
    'two_fas_plain.json',
    'two_fas_encrypted.json',
    'bitwarden.json',
    'and_otp.json',
    'otpauth.txt',
  ];

  for (final name in fixtures) {
    test('a damaged $name reads or fails with a message', () async {
      final text = File('test/fixtures/import/$name').readAsStringSync();
      var i = 0;
      for (final copy in mutations(text)) {
        try {
          await parseAccountFile(copy);
        } on AppError {
          // Expected for most copies.
        } catch (error) {
          fail('Copy $i of $name threw $error');
        }
        i++;
      }
    });
  }

  test('a damaged setup link never throws', () {
    final links = File(
      'test/fixtures/import/otpauth.txt',
    ).readAsLinesSync().where((line) => line.startsWith('otpauth://'));
    for (final link in links) {
      var i = 0;
      for (final copy in mutations(link)) {
        expect(() => OtpAuth.parse(copy), returnsNormally, reason: 'copy $i');
        i++;
      }
    }
  });

  test('a damaged transfer QR code never throws', () {
    final codes = GoogleAuthMigration.encode([
      for (var n = 0; n < 12; n++) testAccount(n),
    ]).codes;
    for (final code in codes) {
      var i = 0;
      for (final copy in mutations(code, count: 300)) {
        expect(
          () => GoogleAuthMigration.parsePart(copy),
          returnsNormally,
          reason: 'copy $i',
        );
        i++;
      }
    }
  });

  test('a transfer QR code with damaged bytes never throws', () {
    final code = GoogleAuthMigration.encode([
      for (var n = 0; n < 10; n++) testAccount(n),
    ]).codes.first;
    final bytes = base64.decode(Uri.parse(code).queryParameters['data']!);
    final random = Random(1);
    for (var i = 0; i < 500; i++) {
      final copy = [...bytes];
      for (var flips = 1 + random.nextInt(4); flips > 0; flips--) {
        copy[random.nextInt(copy.length)] = random.nextInt(256);
      }
      final cut = random.nextBool() ? random.nextInt(copy.length) : copy.length;
      final damaged = Uri(
        scheme: 'otpauth-migration',
        host: 'offline',
        queryParameters: {'data': base64.encode(copy.sublist(0, cut))},
      ).toString();
      expect(
        () => GoogleAuthMigration.parsePart(damaged),
        returnsNormally,
        reason: 'copy $i',
      );
    }
  });
}
