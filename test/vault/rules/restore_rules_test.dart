import 'package:authenticator/models/account.dart';
import 'package:authenticator/models/account_credential.dart';
import 'package:authenticator/models/vault_data.dart';
import 'package:authenticator/vault/rules/restore_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  final held = testAccount(1);
  final deleted = testAccount(2);
  final fresh = testAccount(3);
  final entry = RestoreEntry(
    testVault('work', accounts: [held, deleted, fresh]),
    testVault('work').record,
  );

  VaultContents contents(List<Account> accounts) => (
    accounts: accounts,
    deleted: {accountCredentialFingerprint(deleted)},
    archived: const [],
  );

  group('statusIn', () {
    test('finds the accounts held already and the ones deleted', () {
      final status = entry.statusIn(contents([held]));
      expect(status.held, {held.id});
      expect(status.deleted, {deleted.id});
      expect(status.archived, isEmpty);
    });

    test('tells archived accounts from ones deleted or moved away', () {
      final status = entry.statusIn(
        contents([held]).copyWith(
          archived: [(account: deleted, archivedAt: DateTime.utc(2026))],
        ),
      );
      expect(status.deleted, {deleted.id});
      expect(status.archived, {deleted.id});
    });

    test('reuses its answer while the vault is the same', () {
      final current = contents([held]);
      final first = entry.statusIn(current);
      expect(entry.statusIn(current).held, same(first.held));
      expect(entry.statusIn(current.copyWith()).held, same(first.held));
    });

    test('works it out again once the accounts change', () {
      final current = contents([held]);
      entry.statusIn(current);
      final next = entry.statusIn(current.copyWith(accounts: [held, fresh]));
      expect(next.held, {held.id, fresh.id});
    });
  });

  test('mergeInto leaves out deleted accounts', () {
    final merged = entry.mergeInto(contents([held]), null);
    expect(merged.accounts.map((account) => account.id), [held.id, fresh.id]);
  });

  test('a copy of some accounts starts with none archived', () {
    final source = RestoreEntry(
      testVault(
        'home',
        accounts: [held, fresh],
        archivedAccounts: [(account: deleted, archivedAt: DateTime.utc(2026))],
      ),
      null,
    );
    expect(source.contentsFor(null).archived, hasLength(1));
    final some = source.contentsFor({fresh.id});
    expect(some.accounts.single.id, fresh.id);
    expect(some.archived, isEmpty);
  });
}
