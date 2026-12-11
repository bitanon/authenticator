import 'dart:async';
import 'dart:convert';

import 'package:authenticator/logic/state/restore_session.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/crypto/vault_crypto.dart';
import 'package:authenticator/vault/rules/restore_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late Harness h;
  late String personal;
  late String work;
  late String backup;

  setUp(() async {
    h = await Harness.create();
    personal = await h.setUp();
    work = await h.createVault('Work');
    await h.app.accountActions.import(personal, [
      testAccount(1),
      testAccount(2),
      testAccount(4),
    ]);
    backup = (await h.app.backups.export()).text;
    // This device deletes account 4 after the backup.
    await h.app.accountActions.archive(personal, testAccount(4).id);
    await h.app.accountActions.deleteAllForever(personal);
  });

  tearDown(() => h.dispose());

  /// A session on [on] that picks the backup file.
  RestoreSession sessionOn(Harness on) =>
      RestoreSession(on.app, pick: () async => backup);

  /// A prompt that submits [passphrase] once and closes.
  AskBackupPassphrase answer(String passphrase) =>
      (onSubmit) => onSubmit(passphrase);

  Future<void> noPrompt(Future<void> Function(String) _) =>
      fail('asked for a passphrase');

  /// A backup a later version saved, under the same passphrase.
  String laterBackup() {
    final open = h.app.session.current!;
    return VaultCrypto.seal(
      jsonEncode({'version': 2, 'vaults': <Object?>[]}),
      open.key,
      open.salt,
      VaultCrypto.backupId,
    );
  }

  test('a backup from a later version asks for an update', () async {
    final envelope = backup.replaceFirst('bitanon.1.', 'bitanon.2.');
    for (final file in [laterBackup(), envelope]) {
      final session = RestoreSession(h.app, pick: () async => file);
      addTearDown(session.dispose);
      await expectLater(session.open(noPrompt), throwsA(AppError.newerVersion));
      expect(session.backup, isNull);
    }
  });

  test('opens with the app key and merges into vaults in use', () async {
    final session = sessionOn(h);
    addTearDown(session.dispose);
    await session.open(noPrompt);
    final entries = session.backup!.entries;
    expect(entries.map((entry) => session.choiceOf(entry).mode), [
      RestoreMode.merge,
      RestoreMode.merge,
    ]);
    expect(session.hasWork, isTrue);
    final personalEntry = entries.firstWhere((entry) => entry.id == personal);
    // Account 4 was deleted here, so it can't be picked.
    expect(session.canPick(personalEntry, testAccount(4).id), isFalse);
    expect(session.picksOf(personalEntry), {
      testAccount(1).id,
      testAccount(2).id,
    });
  });

  test('skipping every vault leaves nothing to do', () async {
    final session = sessionOn(h);
    addTearDown(session.dispose);
    await session.open(noPrompt);
    for (final entry in session.backup!.entries) {
      session.chooseMode(entry, RestoreMode.skip);
    }
    expect(session.hasWork, isFalse);
  });

  test('restores the picked accounts only', () async {
    final session = sessionOn(h);
    addTearDown(session.dispose);
    await session.open(noPrompt);
    final workEntry = session.backup!.entries.firstWhere((e) => e.id == work);
    session.chooseMode(workEntry, RestoreMode.skip);
    final personalEntry = session.backup!.entries.firstWhere(
      (e) => e.id == personal,
    );
    session
      ..chooseMode(personalEntry, RestoreMode.copy)
      ..pick(personalEntry, {testAccount(2).id});
    final result = await session.restore();
    expect(result, (vaults: 1, duplicates: 0));
    final copy = h.app.vaults.last;
    expect(copy.contents.accounts.map((a) => a.issuer), ['Issuer 2']);
  });

  test('picking every account again counts as every account', () async {
    final session = sessionOn(h);
    addTearDown(session.dispose);
    await session.open(noPrompt);
    final entry = session.backup!.entries.firstWhere((e) => e.id == personal);
    final every = {for (final account in entry.accounts) account.id};
    session
      ..chooseMode(entry, RestoreMode.copy)
      ..pick(entry, {every.first});
    expect(session.choiceOf(entry).accountIds, {every.first});
    session.pick(entry, every);
    expect(session.choiceOf(entry).accountIds, isNull);
  });

  test('a merge that picks every account it can counts as all', () async {
    final session = sessionOn(h);
    addTearDown(session.dispose);
    await session.open(noPrompt);
    final entry = session.backup!.entries.firstWhere((e) => e.id == personal);
    final one = testAccount(1).id;
    final two = testAccount(2).id;
    session
      ..pick(entry, {two})
      ..pick(entry, {one, two});
    expect(session.choiceOf(entry).accountIds, isNull);
    // So a copy still brings account 4 and the archived accounts.
    session.chooseMode(entry, RestoreMode.copy);
    expect(session.choiceOf(entry).accountIds, isNull);
  });

  test('a new mode keeps what was unticked', () async {
    final session = sessionOn(h);
    addTearDown(session.dispose);
    await session.open(noPrompt);
    final entry = session.backup!.entries.firstWhere((e) => e.id == personal);
    final two = testAccount(2).id;
    final four = testAccount(4).id;
    session
      ..chooseMode(entry, RestoreMode.copy)
      ..pick(entry, {two, four})
      // Merge can't bring account 4, which this device deleted.
      ..chooseMode(entry, RestoreMode.merge);
    expect(session.picksOf(entry), {two});
    // Back in Copy, account 4 is ticked again; account 1 stays unticked.
    session.chooseMode(entry, RestoreMode.copy);
    expect(session.picksOf(entry), {two, four});
  });

  test('an account Merge cannot tick stays unticked after it', () async {
    final session = sessionOn(h);
    addTearDown(session.dispose);
    await session.open(noPrompt);
    final entry = session.backup!.entries.firstWhere((e) => e.id == personal);
    final picked = {testAccount(1).id, testAccount(2).id};
    session
      ..chooseMode(entry, RestoreMode.copy)
      // Unticks account 4, which this device deleted.
      ..pick(entry, picked)
      ..chooseMode(entry, RestoreMode.merge);
    expect(session.picksOf(entry), picked);
    session.chooseMode(entry, RestoreMode.copy);
    expect(session.choiceOf(entry).accountIds, picked);
  });

  group('on first run', () {
    late Harness fresh;

    setUp(() async {
      fresh = await Harness.create();
      addTearDown(fresh.dispose);
    });

    test('asks for the passphrase and holds auto-lock until done', () async {
      final session = sessionOn(fresh);
      await expectLater(
        session.open(answer(otherPassphrase)),
        throwsA(AppError.wrongCredential),
      );
      expect(session.backup, isNull);
      await session.open(answer(passphrase));
      final key = session.backup!.key;
      expect(key, isNot(everyElement(0)));
      expect(fresh.app.session.autoLock.deadline, isNotNull);

      session.dispose();
      expect(key, everyElement(0));
      expect(fresh.app.session.autoLock.deadline, isNull);
    });

    test('a later version is refused once its passphrase opens it', () async {
      final later = laterBackup();
      final session = RestoreSession(fresh.app, pick: () async => later);
      addTearDown(session.dispose);
      await expectLater(
        session.open(answer(passphrase)),
        throwsA(AppError.newerVersion),
      );
      expect(session.backup, isNull);
    });

    test('a backup that opens after the prompt closed is wiped', () async {
      final session = sessionOn(fresh);
      addTearDown(session.dispose);
      final opened = Completer<void>();
      // The prompt closes at once, as on a lock, while the key is derived.
      await session.open((onSubmit) async {
        opened.complete(onSubmit(passphrase));
      });
      await opened.future;
      expect(session.backup, isNull);
      expect(fresh.app.session.autoLock.deadline, isNull);
    });

    test('a backup that opens after the screen left is wiped', () async {
      final session = sessionOn(fresh);
      final opening = session.open((onSubmit) async {
        session.dispose();
        await onSubmit(passphrase);
      });
      await opening;
      expect(session.backup, isNull);
      expect(fresh.app.session.autoLock.deadline, isNull);
    });
  });
}
