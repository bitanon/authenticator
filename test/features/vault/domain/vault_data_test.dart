import 'package:authenticator/features/vault/domain/lock_state.dart';
import 'package:authenticator/features/vault/domain/vault.dart';
import 'package:authenticator/features/vault/domain/vault_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t1 = DateTime(2026, 1, 1);
  final t2 = DateTime(2026, 1, 2);
  final t3 = DateTime(2026, 1, 3);

  Vault vault(String id, {DateTime? archivedAt}) => Vault(
    VaultRecord(id: id, name: id, createdAt: t1, archivedAt: archivedAt),
    emptyContents,
  );

  group('VaultData', () {
    test('needs a backup after a change nobody saved or dismissed', () {
      VaultData data({DateTime? changed, DateTime? backedUp, DateTime? off}) =>
          VaultData(
            changedAt: changed,
            backedUpAt: backedUp,
            reminderDismissedAt: off,
          );
      expect(data().needsBackup, isFalse);
      expect(data(changed: t1).needsBackup, isTrue);
      expect(data(changed: t1, backedUp: t1).needsBackup, isFalse);
      expect(data(changed: t1, backedUp: t2).needsBackup, isFalse);
      expect(data(changed: t2, backedUp: t1).needsBackup, isTrue);
      expect(data(changed: t2, backedUp: t1, off: t3).needsBackup, isFalse);
      expect(data(changed: t3, backedUp: t1, off: t2).needsBackup, isTrue);
    });

    test('splits vaults in use from archived ones', () {
      final data = VaultData(
        vaults: [
          vault('a'),
          vault('b', archivedAt: t2),
          vault('c'),
        ],
      );
      expect(data.active.map((record) => record.id), ['a', 'c']);
      expect(data.archived.map((record) => record.id), ['b']);
      expect(data.byId('b')?.record.isArchived, isTrue);
      expect(data.byId('z'), isNull);
    });

    test('replaces a vault in place, adds a new one at the end', () {
      final data = VaultData(vaults: [vault('a'), vault('b')]);
      final renamed = vault('a').withRecord(
        vault('a').record.copyWith(name: 'Renamed'),
      );
      expect(
        data.withVault(renamed).vaults.map((item) => item.record.name),
        ['Renamed', 'b'],
      );
      expect(data.withVault(vault('c')).vaults.map((item) => item.id), [
        'a',
        'b',
        'c',
      ]);
      expect(data.without('a').vaults.map((item) => item.id), ['b']);
    });

    test('a frozen copy refuses changes in place', () {
      final data = VaultData(vaults: [vault('a')]).frozen();
      expect(() => data.vaults.add(vault('b')), throwsUnsupportedError);
      expect(
        () => data.vaults.single.contents.deleted.add('x'),
        throwsUnsupportedError,
      );
    });
  });

  group('LockState', () {
    test('round-trips', () {
      final state = const LockState(
        biometric: true,
      ).withWrongTries((count: 3, until: t2));
      expect(LockState.fromJson(state.toJson()), state);
      expect(LockState.fromJson(LockState.initial.toJson()), LockState.initial);
    });

    test('reads anything odd as off and no wait', () {
      for (final odd in [
        null,
        'locked',
        {'biometric': 'yes', 'wrongTries': 3},
        {'wrongTries': 0, 'waitUntil': t2.millisecondsSinceEpoch},
        {'wrongTries': 'two', 'waitUntil': t2.millisecondsSinceEpoch},
      ]) {
        expect(LockState.fromJson(odd), LockState.initial, reason: '$odd');
      }
    });
  });
}
