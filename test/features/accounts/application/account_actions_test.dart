import 'package:authenticator/features/accounts/application/account_actions.dart';
import 'package:authenticator/features/accounts/domain/account.dart';
import 'package:authenticator/features/accounts/domain/account_merge.dart';
import 'package:authenticator/features/accounts/domain/otp.dart';
import 'package:authenticator/features/vault/application/vault_session.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

void main() {
  late Harness h;
  late String id;
  AccountActions actions() => h.app.accountActions;
  VaultSession open() => h.app.session.current!;
  List<String> issuers() => [for (final a in h.app.accounts) a.issuer];
  final one = testAccount(1);
  final two = testAccount(2);

  /// Locks and opens the vault again, so its contents come from storage.
  Future<void> reopen() async {
    h.app.session.lock();
    await h.app.session.unlock(id, passphrase);
  }

  setUp(() async {
    h = await Harness.create();
    id = await h.createVault('Personal');
    await actions().import([one, two]);
  });

  tearDown(() => h.dispose());

  test('adding a duplicate, by ID or by credential, changes nothing', () async {
    final sameSecret = _withId(one, accountIdFromQr('other'));
    expect(await actions().add(one), isFalse);
    expect(await actions().add(sameSecret), isFalse);
    expect(await actions().import([one, testAccount(3), testAccount(3)]), 1);
    expect(issuers(), ['Issuer 1', 'Issuer 2', 'Issuer 3']);
  });

  test('an edit never stamps past what a stored account may hold', () async {
    final last = testAccount(6).copyWith(updatedAt: Otp.maxCounter);
    await actions().add(last);
    await actions().edit(last.id, issuer: 'Renamed', label: 'me');
    await reopen();
    final edited = h.app.accounts.firstWhere((a) => a.id == last.id);
    expect((edited.issuer, edited.updatedAt), ('Renamed', Otp.maxCounter));
  });

  test('every change marks the vault as changed since its backup', () async {
    final before = h.app.vaultById(id)!.changedAt;
    h.clock.advance(const Duration(minutes: 5));
    await actions().setPinned(one.id, true);
    expect(h.app.vaultById(id)!.changedAt, h.clock.now());
    expect(h.app.vaultById(id)!.changedAt, isNot(before));
  });

  test('edits, pins and counters are saved with a newer edit time', () async {
    final hotp = testAccount(5, kind: OtpKind.hotp);
    await actions().add(hotp);
    await actions().edit(one.id, issuer: ' Mail ', label: 'me');
    await actions().setPinned(one.id, true);
    await actions().advanceCounter(hotp.id);
    await actions().advanceCounter(one.id);
    await reopen();
    final edited = h.app.accounts.firstWhere((a) => a.id == one.id);
    expect((edited.issuer, edited.label, edited.pinned), ('Mail', 'me', true));
    expect(edited.updatedAt, greaterThan(one.updatedAt));
    expect(edited.counter, 0);
    expect(h.app.accounts.firstWhere((a) => a.id == hotp.id).counter, 1);
  });

  group('trash', () {
    test('delete moves to the trash and records the deletion', () async {
      await actions().delete(one.id);
      expect(issuers(), ['Issuer 2']);
      expect(h.app.trash.single.account.id, one.id);
      expect(h.app.trash.single.deletedAt, h.clock.now());
      expect(open().deleted, {accountCredentialFingerprint(one)});
    });

    test('restore brings it back and clears the record', () async {
      await actions().delete(one.id);
      expect(await actions().restore(one.id), isTrue);
      expect(issuers(), containsAll(['Issuer 1', 'Issuer 2']));
      expect(h.app.trash, isEmpty);
      expect(open().deleted, isEmpty);
    });

    test('restore of an account added again only empties its slot', () async {
      await actions().delete(one.id);
      expect(await actions().add(one), isTrue);
      expect(open().deleted, isEmpty);
      expect(await actions().restore(one.id), isFalse);
      expect(h.app.trash, isEmpty);
      expect(h.app.accounts, hasLength(2));
    });

    test('deleting the same account twice keeps one trash item', () async {
      await actions().delete(one.id);
      await actions().add(one);
      h.clock.advance(const Duration(hours: 1));
      await actions().delete(one.id);
      await reopen();
      expect(h.app.trash.single.deletedAt, h.clock.now());
    });

    test('delete forever and empty keep the deletion records', () async {
      await actions().delete(one.id);
      await actions().delete(two.id);
      await actions().deleteForever(one.id);
      expect([for (final t in h.app.trash) t.account.id], [two.id]);
      await actions().emptyTrash();
      await reopen();
      expect(h.app.trash, isEmpty);
      expect(open().deleted, hasLength(2));
    });
  });

  group('transfer', () {
    late String target;

    setUp(() async {
      target = await h.createVault('Work', secret: otherPassphrase);
      await actions().add(testAccount(9));
      h.app.session.lock();
      await h.app.session.unlock(id, passphrase);
    });

    Future<List<String>> targetIssuers() async {
      h.app.session.lock();
      await h.app.session.unlock(target, otherPassphrase);
      return [for (final a in h.app.accounts) a.issuer];
    }

    test('a copy leaves the account in this vault', () async {
      final copied = await actions().transfer(
        one.id,
        targetId: target,
        passphrase: otherPassphrase,
      );
      expect(copied, isTrue);
      expect(issuers(), ['Issuer 1', 'Issuer 2']);
      expect(await targetIssuers(), ['Issuer 9', 'Issuer 1']);
    });

    test('a move records the deletion here, without the trash', () async {
      await actions().transfer(
        one.id,
        targetId: target,
        passphrase: otherPassphrase,
        move: true,
      );
      expect(issuers(), ['Issuer 2']);
      expect(h.app.trash, isEmpty);
      expect(open().deleted, {accountCredentialFingerprint(one)});
      expect(h.app.vaultById(target)!.changedAt, h.clock.now());
      expect(await targetIssuers(), ['Issuer 9', 'Issuer 1']);
    });

    test('nothing changes when the target holds it already', () async {
      await actions().transfer(
        one.id,
        targetId: target,
        passphrase: otherPassphrase,
      );
      final again = await actions().transfer(
        one.id,
        targetId: target,
        passphrase: otherPassphrase,
        move: true,
      );
      expect(again, isFalse);
      expect(issuers(), ['Issuer 1', 'Issuer 2']);
    });

    test('a wrong passphrase for the target changes no vault', () async {
      final blobs = h.app.store.blobs;
      await expectLater(
        actions().transfer(one.id, targetId: target, passphrase: passphrase),
        throwsA(AppError.wrongCredential),
      );
      expect(h.app.store.blobs, blobs);
      // Only the wait after a wrong passphrase was saved.
      expect(h.app.vaultById(target)!.wrongTries?.count, 1);
    });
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
