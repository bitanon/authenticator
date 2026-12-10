import 'package:authenticator/models/account.dart';
import 'package:authenticator/models/account_credential.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/models/otp_rules.dart';
import 'package:authenticator/models/vault_data.dart';
import 'package:authenticator/vault/actions/account_actions.dart';
import 'package:authenticator/vault/rules/account_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late Harness h;
  late String id;
  AccountActions actions() => h.app.accountActions;
  VaultContents held([String? vault]) => h.app.contentsOf(vault ?? id);
  List<String> issuers([String? vault]) => [
    for (final a in held(vault).accounts) a.issuer,
  ];
  Account find(String accountId) =>
      held().accounts.firstWhere((a) => a.id == accountId);
  final one = testAccount(1);
  final two = testAccount(2);

  /// Locks and unlocks the app, so the vaults come from storage.
  Future<void> reopen() async {
    h.app.session.lock();
    await h.app.session.unlock(passphrase);
  }

  setUp(() async {
    h = await Harness.create();
    id = await h.setUp();
    await actions().import(id, [one, two]);
  });

  tearDown(() => h.dispose());

  test('adding a duplicate, by ID or by credential, changes nothing', () async {
    final sameSecret = _withId(one, accountIdFromQr('other'));
    expect(await actions().add(id, one), isFalse);
    expect(await actions().add(id, sameSecret), isFalse);
    expect(
      await actions().import(id, [one, testAccount(3), testAccount(3)]),
      1,
    );
    expect(issuers(), ['Issuer 1', 'Issuer 2', 'Issuer 3']);
  });

  test('an edit never stamps past what a stored account may hold', () async {
    final last = testAccount(6).copyWith(updatedAt: OtpRules.maxCounter);
    await actions().add(id, last);
    await actions().edit(id, last.id, issuer: 'Renamed', label: 'me');
    await reopen();
    final edited = find(last.id);
    expect((edited.issuer, edited.updatedAt), ('Renamed', OtpRules.maxCounter));
  });

  test('every change counts as a change since the last backup', () async {
    await h.app.backups.markBackedUp(h.clock.now());
    expect(h.app.needsBackup, isFalse);
    h.clock.advance(const Duration(minutes: 5));
    await actions().setPinned(id, one.id, true);
    expect(h.app.data.changedAt, h.clock.now());
    expect(h.app.needsBackup, isTrue);
  });

  test('edits, pins and counters are saved with a newer edit time', () async {
    final hotp = testAccount(5, kind: OtpKind.hotp);
    await actions().add(id, hotp);
    await actions().edit(id, one.id, issuer: ' Mail ', label: 'me');
    await actions().setPinned(id, one.id, true);
    await actions().advanceCounter(id, hotp.id);
    await actions().advanceCounter(id, one.id);
    await reopen();
    final edited = find(one.id);
    expect((edited.issuer, edited.label, edited.pinned), ('Mail', 'me', true));
    expect(edited.updatedAt, greaterThan(one.updatedAt));
    expect(edited.counter, 0);
    expect(find(hotp.id).counter, 1);
  });

  group('archived accounts', () {
    test('archive moves it to Archived accounts and records it', () async {
      await actions().archive(id, one.id);
      expect(issuers(), ['Issuer 2']);
      expect(held().archived.single.account.id, one.id);
      expect(held().archived.single.archivedAt, h.clock.now());
      expect(held().deleted, {accountCredentialFingerprint(one)});
    });

    test('restore brings it back and clears the record', () async {
      await actions().archive(id, one.id);
      expect(await actions().restore(id, one.id), isTrue);
      expect(issuers(), containsAll(['Issuer 1', 'Issuer 2']));
      expect(held().archived, isEmpty);
      expect(held().deleted, isEmpty);
    });

    test('restore of an account added again only empties its slot', () async {
      await actions().archive(id, one.id);
      expect(await actions().add(id, one), isTrue);
      expect(held().deleted, isEmpty);
      expect(await actions().restore(id, one.id), isFalse);
      expect(held().archived, isEmpty);
      expect(held().accounts, hasLength(2));
    });

    test('archiving the same account twice keeps one item', () async {
      await actions().archive(id, one.id);
      await actions().add(id, one);
      h.clock.advance(const Duration(hours: 1));
      await actions().archive(id, one.id);
      await reopen();
      expect(held().archived.single.archivedAt, h.clock.now());
    });

    test('delete forever and empty keep the deletion records', () async {
      await actions().archive(id, one.id);
      await actions().archive(id, two.id);
      await actions().deleteForever(id, one.id);
      expect([for (final t in held().archived) t.account.id], [two.id]);
      await actions().deleteAllForever(id);
      await reopen();
      expect(held().archived, isEmpty);
      expect(held().deleted, hasLength(2));
    });

    test('each vault keeps its own archived accounts', () async {
      final work = await h.createVault('Work');
      await actions().add(work, testAccount(3));
      await actions().archive(work, testAccount(3).id);
      expect(held().archived, isEmpty);
      expect(held(work).archived, hasLength(1));
    });
  });

  group('transfer', () {
    late String target;

    setUp(() async {
      target = await h.createVault('Work');
      await actions().add(target, testAccount(9));
    });

    test('a copy leaves the account in this vault', () async {
      final copied = await actions().transfer(id, one.id, targetId: target);
      expect(copied, isTrue);
      expect(issuers(), ['Issuer 1', 'Issuer 2']);
      expect(issuers(target), ['Issuer 9', 'Issuer 1']);
    });

    test('a move records the deletion here, without archiving', () async {
      h.clock.advance(const Duration(minutes: 1));
      await actions().transfer(id, one.id, targetId: target, move: true);
      expect(issuers(), ['Issuer 2']);
      expect(held().archived, isEmpty);
      expect(held().deleted, {accountCredentialFingerprint(one)});
      expect(h.app.data.changedAt, h.clock.now());
      await reopen();
      expect(issuers(target), ['Issuer 9', 'Issuer 1']);
    });

    test('nothing changes when the target holds it already', () async {
      await actions().transfer(id, one.id, targetId: target);
      final data = h.app.store.data;
      final again = await actions().transfer(
        id,
        one.id,
        targetId: target,
        move: true,
      );
      expect(again, isFalse);
      expect(issuers(), ['Issuer 1', 'Issuer 2']);
      expect(h.app.store.data, data);
    });

    test('never into the same vault or an archived one', () async {
      await expectLater(
        actions().transfer(id, one.id, targetId: id),
        throwsA(isA<AppError>()),
      );
      await h.app.vaultActions.archive(target);
      await expectLater(
        actions().transfer(id, one.id, targetId: target),
        throwsA(AppError.staleRevision),
      );
    });
  });

  test('an archived vault takes no changes', () async {
    await h.app.vaultActions.archive(id);
    await expectLater(
      actions().add(id, testAccount(3)),
      throwsA(AppError.staleRevision),
    );
  });
}

/// The same credential under another ID.
Account _withId(Account account, String id) => Account(
  id: id,
  issuer: account.issuer,
  label: account.label,
  secret: account.secret,
  color: account.color,
);
