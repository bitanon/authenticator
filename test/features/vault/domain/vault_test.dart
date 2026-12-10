import 'dart:convert';

import 'package:authenticator/features/vault/domain/vault.dart';
import 'package:authenticator/features/vault/domain/vault_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t1 = DateTime(2026, 1, 1);
  final t2 = DateTime(2026, 1, 2);

  final record = VaultRecord(id: 'vault-1', name: 'Work', createdAt: t1);

  group('VaultRecord', () {
    test('round-trips through JSON', () {
      final full = VaultRecord(
        id: 'vault-1',
        name: 'Work',
        createdAt: t1,
        archivedAt: t2,
        color: 4,
      );
      for (final value in [full, record]) {
        expect(VaultRecord.fromJson(jsonDecode(jsonEncode(value))), value);
      }
    });

    test('needs every field, each of the right kind', () {
      final json = record.toJson();
      for (final key in json.keys) {
        expect(
          VaultRecord.fromJson({...json}..remove(key)),
          isNull,
          reason: key,
        );
      }
      for (final (key, odd) in [
        ('id', 'Upper'),
        ('id', ''),
        ('name', 3),
        ('createdAt', 'today'),
        ('createdAt', 8640000000000001),
        ('archivedAt', 'yesterday'),
        ('color', -1),
        ('color', 'blue'),
      ]) {
        expect(
          VaultRecord.fromJson({...json, key: odd}),
          isNull,
          reason: '$key: $odd',
        );
      }
    });

    test('moves to and from Archived vaults', () {
      final archived = record.withArchivedAt(t2);
      expect(archived.isArchived, isTrue);
      expect(archived.copyWith(name: 'Renamed').archivedAt, t2);
      expect(archived.withArchivedAt(null), record);
    });

    test('keeps everything but the ID and name in a copy', () {
      final copy = record
          .withArchivedAt(t2)
          .copyWith(id: 'vault-2', name: 'Work 2');
      expect(copy.id, 'vault-2');
      expect(copy.name, 'Work 2');
      expect(copy.createdAt, t1);
      expect(copy.archivedAt, t2);
    });
  });

  group('IDs', () {
    test('use a short, safe alphabet', () {
      for (final id in ['', 'Work', 'a b', 'a.b', 'a/b', 'x' * 65]) {
        expect(isValidVaultId(id), isFalse, reason: id);
      }
      expect(isValidVaultId('work-2'), isTrue);
    });

    test('new IDs are valid and unique', () {
      final ids = {for (var i = 0; i < 200; i++) newVaultId()};
      expect(ids, hasLength(200));
      expect(ids.every(isValidVaultId), isTrue);
    });
  });

  test('storedTime reads only times a DateTime can hold', () {
    expect(storedTime(t1.millisecondsSinceEpoch), t1);
    for (final odd in [null, 'today', 1.5, 8640000000000001]) {
      expect(storedTime(odd), isNull, reason: '$odd');
    }
  });

  group('names', () {
    test('validateVaultName explains what is wrong', () {
      expect(validateVaultName('  '), 'Enter a name');
      expect(validateVaultName('x' * 41), 'Use 40 characters or fewer');
      expect(validateVaultName('a\u0001b'), 'Remove special characters');
      expect(
        validateVaultName(' work ', existing: ['Work']),
        'That name is already in use',
      );
      expect(validateVaultName('Home', existing: ['Work']), isNull);
    });

    test('uniqueVaultName counts up and stays within the limit', () {
      expect(uniqueVaultName('Work', ['Home']), 'Work');
      expect(uniqueVaultName('Work', ['work', 'Work 2']), 'Work 3');
      final long = 'x' * 40;
      expect(uniqueVaultName(long, [long]), '${'x' * 38} 2');
    });

    test('sanitizedVaultName never gives an empty or taken name', () {
      expect(sanitizedVaultName(' \n '), defaultVaultName);
      expect(sanitizedVaultName('', existing: ['Personal']), 'Personal 2');
      expect(sanitizedVaultName('My\tVault'), 'My Vault');
      expect(sanitizedVaultName('y' * 50), 'y' * 40);
    });
  });
}
