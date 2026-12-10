import 'dart:convert';

import 'package:authenticator/features/vault/domain/vault.dart';
import 'package:authenticator/features/vault/domain/vault_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t1 = DateTime(2026, 1, 1);
  final t2 = DateTime(2026, 1, 2);
  final t3 = DateTime(2026, 1, 3);

  VaultRecord record({
    DateTime? changed,
    DateTime? backedUp,
    DateTime? dismissed,
  }) => VaultRecord(
    id: 'vault-1',
    name: 'Work',
    createdAt: t1,
    changedAt: changed,
    backedUpAt: backedUp,
    reminderDismissedAt: dismissed,
  );

  group('VaultRecord', () {
    test('round-trips through JSON', () {
      final full = VaultRecord(
        id: 'vault-1',
        name: 'Work',
        createdAt: t1,
        biometric: true,
        changedAt: t2,
        backedUpAt: t1,
        reminderDismissedAt: t2,
        archivedAt: t3,
        color: 4,
        wrongTries: (count: 3, until: t3),
      );
      for (final value in [full, record()]) {
        expect(VaultRecord.fromJson(jsonDecode(jsonEncode(value))), value);
      }
    });

    test('reads an unreadable color as the one its ID picks', () {
      final json = record().toJson();
      for (final odd in [-1, 'blue', 2.5]) {
        expect(VaultRecord.fromJson({...json, 'color': odd})?.color, isNull);
      }
    });

    test('needs an ID, a name, a creation time and the biometric flag', () {
      final json = record().toJson();
      for (final key in ['id', 'name', 'createdAt', 'biometric']) {
        expect(VaultRecord.fromJson({...json}..remove(key)), isNull);
      }
      expect(VaultRecord.fromJson({...json, 'id': allVaultsId}), isNull);
      expect(VaultRecord.fromJson({...json, 'id': 'Upper'}), isNull);
      expect(VaultRecord.fromJson({...json, 'createdAt': 'today'}), isNull);
    });

    test('reads an unreadable optional time as never', () {
      final json = {...record().toJson(), 'changedAt': 'yesterday'};
      expect(VaultRecord.fromJson(json)?.changedAt, isNull);
    });

    test('needs a backup after a change nobody saved or dismissed', () {
      expect(record().needsBackup, isFalse);
      expect(record(changed: t1).needsBackup, isTrue);
      expect(record(changed: t1, backedUp: t1).needsBackup, isFalse);
      expect(record(changed: t1, backedUp: t2).needsBackup, isFalse);
      expect(record(changed: t2, backedUp: t1).needsBackup, isTrue);
      expect(
        record(changed: t2, backedUp: t1, dismissed: t3).needsBackup,
        isFalse,
      );
      expect(
        record(changed: t3, backedUp: t1, dismissed: t2).needsBackup,
        isTrue,
      );
    });

    test('moves to and from Archived vaults', () {
      final archived = record().withArchivedAt(t2);
      expect(archived.isArchived, isTrue);
      expect(archived.copyWith(name: 'Renamed').archivedAt, t2);
      expect(archived.withArchivedAt(null), record());
    });
  });

  group('IDs', () {
    test('reserve the full backup ID and device names', () {
      expect(isValidEnvelopeId(allVaultsId), isTrue);
      expect(isValidVaultId(allVaultsId), isFalse);
      for (final id in ['', 'con', 'lpt1', 'Work', 'a b', 'a.b', 'x' * 65]) {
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
