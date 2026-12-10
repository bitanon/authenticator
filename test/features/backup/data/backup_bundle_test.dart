import 'dart:convert';
import 'dart:typed_data';

import 'package:authenticator/features/backup/data/backup_bundle.dart';
import 'package:authenticator/features/vault/data/vault_crypto.dart';
import 'package:authenticator/features/vault/domain/vault.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _throws(AppError error) => throwsA(same(error));

void main() {
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  final salt = Uint8List.fromList(List.generate(16, (i) => i));
  final created = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  BackupVault vault(String id, String name) => BackupVault(
    record: VaultRecord(id: id, name: name, createdAt: created),
    blob: VaultCrypto.seal('{"vault":"$id"}', key, salt, id),
  );

  final vaults = [vault('work', 'Work'), vault('home', 'Home')];

  group('a sealed backup', () {
    late String sealed;
    setUpAll(() async {
      sealed = await BackupBundle.seal(vaults, 'backup password');
    });

    test('opens with its password to the same vaults', () async {
      expect(VaultCrypto.envelopeId(sealed), allVaultsId);
      final opened = await BackupBundle.open(sealed, 'backup password');
      expect(
        [for (final v in opened) v.record],
        [for (final v in vaults) v.record],
      );
      expect(
        [for (final v in opened) v.blob],
        [for (final v in vaults) v.blob],
      );
    });

    test('refuses a wrong password', () {
      expect(
        BackupBundle.open(sealed, 'wrong password'),
        _throws(AppError.wrongCredential),
      );
    });

    test('is told apart from a single vault file', () {
      expect(
        BackupBundle.open(vaults.first.blob, 'backup password'),
        _throws(AppError.unsupportedFile),
      );
    });
  });

  group('decode', () {
    Map<String, Object?> json() =>
        jsonDecode(BackupBundle.encode(vaults)) as Map<String, Object?>;
    final first =
        (json()['vaults'] as List<Object?>).first as Map<String, Object?>;

    test('round-trips with encode', () {
      final read = BackupBundle.decode(BackupBundle.encode(vaults));
      expect([for (final v in read) v.record.id], ['work', 'home']);
    });

    test('rejects a damaged bundle', () {
      final cases = <String, Object?>{
        'not JSON': '{',
        'unknown version': {...json(), 'version': 2},
        'repeated ID': {
          ...json(),
          'vaults': [first, first],
        },
        'envelope of another vault': {
          ...json(),
          'vaults': [
            {...first, 'id': 'other'},
          ],
        },
        'reserved ID': {
          ...json(),
          'vaults': [
            {...first, 'id': allVaultsId},
          ],
        },
        'no name': {
          ...json(),
          'vaults': [
            {...first}..remove('name'),
          ],
        },
        'not an envelope': {
          ...json(),
          'vaults': [
            {...first, 'blob': 'text'},
          ],
        },
        'too many vaults': {
          ...json(),
          'vaults': List.filled(BackupBundle.maxVaults + 1, first),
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

    test('encode keeps to the vault limit', () {
      final many = List.filled(BackupBundle.maxVaults + 1, vaults.first);
      expect(() => BackupBundle.encode(many), _throws(AppError.tooLarge));
    });
  });
}
