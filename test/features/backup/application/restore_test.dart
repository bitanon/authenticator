import 'package:authenticator/features/accounts/domain/account_merge.dart';
import 'package:authenticator/features/backup/application/restore.dart';
import 'package:authenticator/features/backup/application/restore_entry.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';
import 'backup_test.dart' show backupPassword;

void main() {
  late Harness h;
  late String personal;
  late String work;
  late String backup;
  RestoreActions restores() => h.app.restores;
  List<String> issuers() => [for (final a in h.app.accounts) a.issuer];

  RestoreEntry entryFor(OpenedBackup opened, String id) =>
      opened.entries.firstWhere((entry) => entry.id == id);

  setUp(() async {
    h = await Harness.create();
    work = await h.createVault('Work', secret: otherPassphrase);
    await h.app.accountActions.add(testAccount(9));
    personal = await h.createVault('Personal');
    await h.app.accountActions.import([testAccount(1), testAccount(2)]);
    await h.app.accountActions.add(testAccount(4));
    await h.app.accountActions.delete(testAccount(4).id);
    backup = (await h.app.backups.exportAll(backupPassword)).text;
  });

  tearDown(() => h.dispose());

  test('a fresh device adds every vault as it was', () async {
    final fresh = await Harness.create();
    addTearDown(fresh.dispose);
    final restores = fresh.app.restores;
    await expectLater(
      restores.openBackup(backup),
      throwsA(AppError.needsPassword),
    );
    await expectLater(
      restores.openBackup(backup, password: passphrase),
      throwsA(AppError.wrongCredential),
    );
    final opened = await restores.openBackup(backup, password: backupPassword);
    addTearDown(opened.dispose);
    expect(
      opened.entries.map((e) => e.modes.first),
      everyElement(RestoreMode.add),
    );
    final result = await restores.applyRestore(opened, {
      for (final entry in opened.entries)
        entry.id: (mode: RestoreMode.add, accountIds: null),
    });
    expect(result, (vaults: 2, duplicates: 0));
    expect(fresh.app.store.blob(personal), h.app.store.blob(personal));
    expect(await fresh.app.session.unlock(personal, passphrase), isTrue);
    expect(fresh.app.trash.single.account.issuer, 'Issuer 4');
  });

  test(
    'a merge keeps deletions made here and ignores the backup trash',
    () async {
      await h.app.accountActions.restore(testAccount(4).id);
      await h.app.accountActions.delete(testAccount(1).id);
      await h.app.accountActions.add(testAccount(3));
      final opened = await restores().openBackup(
        backup,
        password: backupPassword,
      );
      addTearDown(opened.dispose);
      final entry = entryFor(opened, personal);
      expect(entry.modes.first, RestoreMode.merge);
      expect(await restores().unlockEntry(entry), isTrue);
      expect(entry.needsLocalPassphrase, isFalse);
      await restores().applyRestore(opened, {
        personal: (mode: RestoreMode.merge, accountIds: null),
      });
      expect(issuers(), unorderedEquals(['Issuer 2', 'Issuer 4', 'Issuer 3']));
      expect(h.app.trash.single.account.issuer, 'Issuer 1');
      expect(h.app.session.current!.deleted, {
        accountCredentialFingerprint(testAccount(1)),
      });
    },
  );

  test(
    'merging into a locked vault opens it with the same passphrase',
    () async {
      h.app.session.lock();
      final opened = await restores().openBackup(
        backup,
        password: backupPassword,
      );
      addTearDown(opened.dispose);
      final entry = entryFor(opened, personal);
      expect(await restores().unlockEntry(entry), isFalse);
      expect(
        await restores().unlockEntry(entry, passphrase: passphrase),
        isTrue,
      );
      expect(entry.needsLocalPassphrase, isFalse);
      expect(entry.localPayload!.accounts, hasLength(2));
      final result = await restores().applyRestore(opened, {
        personal: (mode: RestoreMode.merge, accountIds: null),
      });
      expect(result, (vaults: 1, duplicates: 0));
    },
  );

  test(
    'after a passphrase change, a merge asks for this device\'s one',
    () async {
      await h.app.vaultActions.changePassphrase(
        current: passphrase,
        next: otherPassphrase,
      );
      h.app.session.lock();
      final opened = await restores().openBackup(
        backup,
        password: backupPassword,
      );
      addTearDown(opened.dispose);
      final entry = entryFor(opened, personal);
      expect(
        await restores().unlockEntry(entry, passphrase: passphrase),
        isTrue,
      );
      expect(entry.needsLocalPassphrase, isTrue);
      // The backup's passphrase was never tried here, so nothing waits.
      expect(h.app.session.waitFor(personal), Duration.zero);
      await expectLater(
        restores().applyRestore(opened, {
          personal: (mode: RestoreMode.merge, accountIds: null),
        }),
        throwsA(AppError.needsPassword),
      );
      await restores().unlockLocal(entry, otherPassphrase);
      await restores().applyRestore(opened, {
        personal: (mode: RestoreMode.merge, accountIds: null),
      });
      expect(await h.app.session.unlock(personal, otherPassphrase), isTrue);
    },
  );

  test('a vault in Archived vaults only comes back as a copy', () async {
    await h.app.vaultActions.archive(work);
    final opened = await restores().openBackup(
      backup,
      password: backupPassword,
    );
    addTearDown(opened.dispose);
    final entry = entryFor(opened, work);
    expect(entry.modes, [RestoreMode.copy, RestoreMode.skip]);
    await expectLater(
      restores().applyRestore(opened, {
        work: (mode: RestoreMode.merge, accountIds: null),
      }),
      throwsA(AppError.staleRevision),
    );
    await restores().unlockEntry(entry, passphrase: otherPassphrase);
    await restores().applyRestore(opened, {
      work: (mode: RestoreMode.copy, accountIds: null),
    });
    final copy = h.app.vaults.firstWhere((v) => v.id != personal);
    expect((copy.id, copy.name), ('vault-3', 'Work'));
    expect(h.app.archivedVaults.single.id, work);
    expect(await h.app.session.unlock(copy.id, otherPassphrase), isTrue);
    expect(issuers(), ['Issuer 9']);
  });

  test('choosing some accounts seals them again with an empty trash', () async {
    final fresh = await Harness.create();
    addTearDown(fresh.dispose);
    final opened = await fresh.app.restores.openBackup(
      backup,
      password: backupPassword,
    );
    addTearDown(opened.dispose);
    final choice = (mode: RestoreMode.add, accountIds: {testAccount(2).id});
    await expectLater(
      fresh.app.restores.applyRestore(opened, {personal: choice}),
      throwsA(AppError.needsPassword),
    );
    final entry = entryFor(opened, personal);
    await fresh.app.restores.unlockEntry(entry, passphrase: passphrase);
    await fresh.app.restores.applyRestore(opened, {personal: choice});
    expect(fresh.app.vaults.single.name, 'Personal');
    expect(await fresh.app.session.unlock(personal, passphrase), isTrue);
    expect([for (final a in fresh.app.accounts) a.issuer], ['Issuer 2']);
    expect(fresh.app.trash, isEmpty);
  });

  test(
    'the backup key opens this vault when its passphrase is unchanged',
    () async {
      h.app.session.lock();
      final opened = await restores().openBackup(
        backup,
        password: backupPassword,
      );
      addTearDown(opened.dispose);
      final entry = entryFor(opened, personal);
      expect(
        await restores().unlockEntry(entry, passphrase: passphrase),
        isTrue,
      );
      expect(entry.needsLocalPassphrase, isFalse);
    },
  );

  test('an entry closed during a slow unlock keeps no key', () async {
    h.app.session.lock();
    final opened = await restores().openBackup(
      backup,
      password: backupPassword,
    );
    final entry = entryFor(opened, personal);
    final pending = restores().unlockEntry(entry, passphrase: passphrase);
    opened.dispose();
    await pending;
    expect((entry.isOpen, entry.localPayload), (false, null));
  });

  test('a vault file opens with the open vault\'s key', () async {
    final file = (await h.app.backups.exportOpenVault()).text;
    final opened = await restores().openBackup(file);
    addTearDown(opened.dispose);
    expect(opened.entries.single.isOpen, isTrue);
    expect(opened.entries.single.modes.first, RestoreMode.merge);

    final fresh = await Harness.create();
    addTearDown(fresh.dispose);
    await expectLater(
      fresh.app.restores.openBackup(file),
      throwsA(AppError.needsPassword),
    );
    final elsewhere = await fresh.app.restores.openBackup(
      file,
      password: passphrase,
    );
    addTearDown(elsewhere.dispose);
    await fresh.app.restores.applyRestore(elsewhere, {
      personal: (mode: RestoreMode.add, accountIds: null),
    });
    expect(fresh.app.vaults.single.name, 'Personal');
  });
}
