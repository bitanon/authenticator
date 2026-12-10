import 'package:authenticator/models/account_credential.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/actions/restore_actions.dart';
import 'package:authenticator/vault/rules/restore_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late Harness h;
  late String personal;
  late String work;
  late String backup;
  RestoreActions restores() => h.app.restores;
  List<String> issuers(Harness on, String id) => [
    for (final a in on.accountsOf(id)) a.issuer,
  ];
  const all = (mode: RestoreMode.merge, accountIds: null);

  RestoreEntry entryFor(OpenedBackup opened, String id) =>
      opened.entries.firstWhere((entry) => entry.id == id);

  /// [opened] with every entry given its first mode.
  Map<String, RestoreChoice> firstModes(OpenedBackup opened) => {
    for (final entry in opened.entries)
      entry.id: (mode: entry.modes.first, accountIds: null),
  };

  setUp(() async {
    h = await Harness.create();
    personal = await h.setUp();
    work = await h.createVault('Work');
    await h.app.accountActions.add(work, testAccount(9));
    await h.app.vaultActions.archive(work);
    await h.app.accountActions.import(personal, [
      testAccount(1),
      testAccount(2),
      testAccount(4),
    ]);
    await h.app.accountActions.archive(personal, testAccount(4).id);
    backup = (await h.app.backups.export()).text;
  });

  tearDown(() => h.dispose());

  group('on first run', () {
    late Harness fresh;

    setUp(() async {
      fresh = await Harness.create();
      addTearDown(fresh.dispose);
    });

    test('a file that is not a backup is refused before asking', () {
      expect(
        () => fresh.app.restores.openWithAppKey(h.app.store.data!),
        throwsA(AppError.unsupportedFile),
      );
      expect(
        () => fresh.app.restores.openWithAppKey('not a backup'),
        throwsA(AppError.unsupportedFile),
      );
    });

    test('the backup opens with the passphrase it was saved under', () async {
      expect(fresh.app.restores.openWithAppKey(backup), isNull);
      await expectLater(
        fresh.app.restores.openWithPassphrase(backup, otherPassphrase),
        throwsA(AppError.wrongCredential),
      );
      final opened = await fresh.app.restores.openWithPassphrase(
        backup,
        passphrase,
      );
      addTearDown(opened.dispose);
      expect(
        opened.entries.map((e) => e.modes.first),
        everyElement(RestoreMode.add),
      );
    });

    test('every vault comes back as it was, and the app unlocks', () async {
      final opened = await fresh.app.restores.openWithPassphrase(
        backup,
        passphrase,
      );
      addTearDown(opened.dispose);
      final result = await fresh.app.restores.applyRestore(
        opened,
        firstModes(opened),
      );
      expect(result, (vaults: 2, duplicates: 0));
      expect(fresh.app.isUnlocked, isTrue);
      expect(fresh.app.vaults.single.id, personal);
      expect(fresh.app.archivedVaults.single.id, work);
      expect(issuers(fresh, personal), ['Issuer 1', 'Issuer 2']);
      expect(issuers(fresh, work), ['Issuer 9']);
      expect(
        fresh.app.contentsOf(personal).archived.single.account.issuer,
        'Issuer 4',
      );
      expect(fresh.app.biometricEnabled, isFalse);
    });

    test("the backup's passphrase becomes the app's", () async {
      final opened = await fresh.app.restores.openWithPassphrase(
        backup,
        passphrase,
      );
      await fresh.app.restores.applyRestore(opened, firstModes(opened));
      opened.dispose();
      fresh.app.session.lock();
      expect(await fresh.app.session.unlock(passphrase), isTrue);
      // Backups from either device open on the other without a prompt.
      final again = (await fresh.app.backups.export()).text;
      final reopened = restores().openWithAppKey(again);
      expect(reopened, isNotNull);
      reopened!.dispose();
    });

    test('skipping every vault sets nothing', () async {
      final opened = await fresh.app.restores.openWithPassphrase(
        backup,
        passphrase,
      );
      addTearDown(opened.dispose);
      final result = await fresh.app.restores.applyRestore(opened, {});
      expect(result, (vaults: 0, duplicates: 0));
      expect(fresh.app.hasPassphrase, isFalse);
    });
  });

  test('opens without a prompt while the passphrase is the same', () async {
    final opened = restores().openWithAppKey(backup);
    expect(opened, isNotNull);
    addTearDown(opened!.dispose);
    expect(entryFor(opened, personal).modes.first, RestoreMode.merge);
    // An archived vault here can't be merged into.
    expect(entryFor(opened, work).modes, [RestoreMode.copy, RestoreMode.skip]);
  });

  test('after a passphrase change, asks for the old one', () async {
    await h.app.passphrase.changePassphrase(
      current: passphrase,
      next: otherPassphrase,
    );
    expect(restores().openWithAppKey(backup), isNull);
    final opened = await restores().openWithPassphrase(backup, passphrase);
    addTearDown(opened.dispose);
    await h.app.accountActions.archive(personal, testAccount(1).id);
    await h.app.accountActions.deleteAllForever(personal);
    await restores().applyRestore(opened, {personal: all});
    // The backup's passphrase was checked against the file, not the app,
    // so nothing waits.
    expect(h.app.session.wait, Duration.zero);
    h.app.session.lock();
    expect(await h.app.session.unlock(otherPassphrase), isTrue);
    expect(issuers(h, personal), ['Issuer 2']);
  });

  test('a merge keeps deletions made here, ignores archived ones', () async {
    await h.app.accountActions.restore(personal, testAccount(4).id);
    await h.app.accountActions.archive(personal, testAccount(1).id);
    await h.app.accountActions.add(personal, testAccount(3));
    final opened = restores().openWithAppKey(backup)!;
    addTearDown(opened.dispose);
    await restores().applyRestore(opened, {personal: all});
    expect(
      issuers(h, personal),
      unorderedEquals(['Issuer 2', 'Issuer 4', 'Issuer 3']),
    );
    final held = h.app.contentsOf(personal);
    expect(held.archived.single.account.issuer, 'Issuer 1');
    expect(held.deleted, {accountCredentialFingerprint(testAccount(1))});
  });

  test('an archived vault here only comes back as a copy', () async {
    final opened = restores().openWithAppKey(backup)!;
    addTearDown(opened.dispose);
    await expectLater(
      restores().applyRestore(opened, {work: all}),
      throwsA(AppError.staleRevision),
    );
    await restores().applyRestore(opened, {
      work: (mode: RestoreMode.copy, accountIds: null),
    });
    // The copy is archived, as the backup held it.
    final copy = h.app.archivedVaults.firstWhere((v) => v.id != work);
    expect((copy.id, copy.name), ('vault-3', 'Work'));
    expect(issuers(h, copy.id), ['Issuer 9']);
  });

  test('a vault deleted forever here comes back under its own ID', () async {
    await h.app.vaultActions.deleteForever(work);
    final opened = restores().openWithAppKey(backup)!;
    addTearDown(opened.dispose);
    expect(entryFor(opened, work).modes.first, RestoreMode.add);
    await restores().applyRestore(opened, {
      work: (mode: RestoreMode.add, accountIds: null),
    });
    expect(h.app.archivedVaults.single.id, work);
  });

  test('choosing some accounts leaves archived ones behind', () async {
    final opened = restores().openWithAppKey(backup)!;
    addTearDown(opened.dispose);
    await restores().applyRestore(opened, {
      personal: (mode: RestoreMode.copy, accountIds: {testAccount(2).id}),
    });
    final copy = h.app.vaults.firstWhere((v) => v.id != personal);
    expect(copy.name, 'Personal 2');
    expect(issuers(h, copy.id), ['Issuer 2']);
    expect(h.app.contentsOf(copy.id).archived, isEmpty);
  });

  test("the app's own vaults are not a backup", () async {
    final data = h.app.store.data!;
    expect(
      () => restores().openWithAppKey(data),
      throwsA(AppError.unsupportedFile),
    );
    await expectLater(
      restores().openWithPassphrase(data, passphrase),
      throwsA(AppError.unsupportedFile),
    );
  });

  test('a restore needs the app unlocked once a passphrase is set', () async {
    final opened = restores().openWithAppKey(backup)!;
    addTearDown(opened.dispose);
    h.app.session.lock();
    await expectLater(
      restores().applyRestore(opened, {personal: all}),
      throwsA(AppError.sessionChanged),
    );
  });
}
