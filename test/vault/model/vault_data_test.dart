import 'package:authenticator/vault/model/account.dart';
import 'package:authenticator/vault/model/lock_state.dart';
import 'package:authenticator/vault/model/vault_data.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  final t2 = DateTime(2026, 1, 2);

  group('VaultData', () {
    test('splits vaults in use from archived ones', () {
      final data = VaultData(
        vaults: [
          testVault('a'),
          testVault('b', archivedAt: t2),
          testVault('c'),
        ],
      );
      expect(data.active.map((record) => record.id), ['a', 'c']);
      expect(data.archived.map((record) => record.id), ['b']);
      expect(data.byId('b')?.record.isArchived, isTrue);
      expect(data.byId('z'), isNull);
    });

    test('replaces a vault in place, adds a new one at the end', () {
      final data = VaultData(vaults: [testVault('a'), testVault('b')]);
      final renamed = testVault('a').withRecord(
        testVault('a').record.copyWith(name: 'Renamed'),
      );
      expect(
        data.withVault(renamed).vaults.map((item) => item.record.name),
        ['Renamed', 'b'],
      );
      expect(data.withVault(testVault('c')).vaults.map((item) => item.id), [
        'a',
        'b',
        'c',
      ]);
      expect(data.without('a').vaults.map((item) => item.id), ['b']);
    });

    test('freezing again keeps the vaults it froze before', () {
      final before = VaultData(
        vaults: [
          testVault('a', accounts: <Account>[]),
          testVault('b', accounts: <Account>[]),
        ],
      ).frozen();
      final changed = before.withVault(
        testVault('b', accounts: <Account>[testAccount(1)]),
      );
      final after = changed.frozen(since: before);
      expect(after.vaults.first, same(before.vaults.first));
      expect(after.vaults.last, isNot(same(changed.vaults.last)));
      expect(
        () => after.vaults.last.contents.accounts.add(testAccount(2)),
        throwsUnsupportedError,
      );
    });

    test('a frozen copy refuses changes in place', () {
      final data = VaultData(vaults: [testVault('a')]).frozen();
      expect(() => data.vaults.add(testVault('b')), throwsUnsupportedError);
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
