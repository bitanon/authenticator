import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/models/vault_data.dart';
import 'package:authenticator/vault/crypto/vault_crypto.dart';
import 'package:authenticator/vault/storage/backup_bundle.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';
import '../../support/known_answers.dart';

Matcher _throws(AppError error) => throwsA(same(error));

void main() {
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  final otherKey = Uint8List.fromList(List.generate(32, (i) => 255 - i));
  final salt = Uint8List.fromList(knownSalt);
  final created = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  final vaults = [
    testVault(
      'work',
      name: 'Work',
      createdAt: created,
      accounts: [testAccount(4)],
    ),
    testVault(
      'home',
      name: 'Home',
      createdAt: created,
      archivedAt: created,
      accounts: [testAccount(4)],
    ),
  ];

  group('a sealed backup', () {
    final sealed = BackupBundle.seal(vaults, key, salt);

    test('opens with the key it was sealed under', () {
      expect(VaultCrypto.envelopeId(sealed), VaultCrypto.backupId);
      expect(VaultCrypto.saltOf(sealed), salt);
      final opened = VaultCrypto.open(
        sealed,
        key,
        expectedId: VaultCrypto.backupId,
      );
      final read = BackupBundle.decode(opened.json);
      expect(
        [for (final v in read) v.record],
        [for (final v in vaults) v.record],
      );
      expect(read.last.record.isArchived, isTrue);
      expect(read.first.contents.accounts.single.id, testAccount(4).id);
    });

    test('refuses another key', () {
      expect(
        () => VaultCrypto.open(sealed, otherKey),
        _throws(AppError.wrongCredential),
      );
    });
  });

  test('opens a backup sealed outside Dart', () {
    final text = File('test/fixtures/formats/backup.anon').readAsStringSync();
    final opened = VaultCrypto.open(
      text,
      Uint8List.fromList(knownKey),
      expectedId: VaultCrypto.backupId,
    );
    expectKnownVault(BackupBundle.decode(opened.json).single);
  });

  group('decode', () {
    Map<String, Object?> json() =>
        jsonDecode(BackupBundle.encode(vaults)) as Map<String, Object?>;
    final first =
        (json()['vaults']! as List<Object?>).first! as Map<String, Object?>;

    test('round-trips with encode', () {
      final read = BackupBundle.decode(BackupBundle.encode(vaults));
      expect([for (final v in read) v.record.id], ['work', 'home']);
    });

    test('rejects a damaged bundle', () {
      final cases = <String, Object?>{
        'not JSON': '{',
        'version 0': {...json(), 'version': 0},
        'version as text': {...json(), 'version': '2'},
        'no vaults': json()..remove('vaults'),
        'repeated ID': {
          ...json(),
          'vaults': [first, first],
        },
        'no name': {
          ...json(),
          'vaults': [
            {...first}..remove('name'),
          ],
        },
        'no accounts': {
          ...json(),
          'vaults': [
            {...first}..remove('accounts'),
          ],
        },
        'too many vaults': {
          ...json(),
          'vaults': [
            for (var i = 0; i <= VaultData.maxVaults; i++)
              {...first, 'id': 'v$i'},
          ],
        },
      };
      cases.forEach((reason, value) {
        final text = value is String ? value : jsonEncode(value);
        expect(
          () => BackupBundle.decode(text),
          _throws(AppError.unsupportedFile),
          reason: reason,
        );
      });
    });

    test('tells a later version apart from damage', () {
      final cases = <String, Object?>{
        'version 2': {...json(), 'version': 2},
        'version 2 in a new shape': {'version': 2, 'vaults': 'elsewhere'},
      };
      cases.forEach((reason, value) {
        expect(
          () => BackupBundle.decode(jsonEncode(value)),
          _throws(AppError.newerVersion),
          reason: reason,
        );
      });
    });

    test('encode keeps to the vault limit', () {
      final many = [
        for (var i = 0; i <= VaultData.maxVaults; i++) testVault('v$i'),
      ];
      expect(() => BackupBundle.encode(many), _throws(AppError.tooLarge));
    });
  });
}
