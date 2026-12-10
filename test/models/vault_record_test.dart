import 'dart:convert';

import 'package:authenticator/models/vault_record.dart';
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

  test('IDs use a short, safe alphabet', () {
    for (final id in ['', 'Work', 'a b', 'a.b', 'a/b', 'x' * 65]) {
      expect(isValidVaultId(id), isFalse, reason: id);
    }
    expect(isValidVaultId('work-2'), isTrue);
  });

  test('storedTime reads only times a DateTime can hold', () {
    expect(storedTime(t1.millisecondsSinceEpoch), t1);
    for (final odd in [null, 'today', 1.5, 8640000000000001]) {
      expect(storedTime(odd), isNull, reason: '$odd');
    }
  });
}
