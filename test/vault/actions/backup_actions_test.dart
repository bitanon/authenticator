import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/crypto/vault_crypto.dart';
import 'package:authenticator/vault/storage/backup_bundle.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late Harness h;
  late String personal;
  late String work;

  setUp(() async {
    h = await Harness.create();
    personal = await h.setUp();
    work = await h.createVault('Work');
    await h.app.accountActions.add(personal, testAccount(1));
    await h.app.accountActions.add(work, testAccount(2));
  });

  tearDown(() => h.dispose());

  test('a backup holds every vault, archived ones included', () async {
    await h.app.vaultActions.archive(work);
    final backup = await h.app.backups.export();
    expect(backup.madeAt, h.clock.now());
    expect(VaultCrypto.envelopeId(backup.text), VaultCrypto.backupId);
    final opened = await VaultCrypto.openWithCredential(
      backup.text,
      passphrase,
      expectedId: VaultCrypto.backupId,
    );
    final vaults = BackupBundle.decode(opened.json);
    expect([for (final v in vaults) v.record.name], ['Personal', 'Work']);
    expect(vaults.last.record.isArchived, isTrue);
    expect(vaults.last.contents.accounts.single.issuer, 'Issuer 2');
  });

  test('a backup opens with the passphrase only', () async {
    final backup = await h.app.backups.export();
    await expectLater(
      VaultCrypto.openWithCredential(backup.text, otherPassphrase),
      throwsA(AppError.wrongCredential),
    );
  });

  test(
    'the reminder shows after a change, until a backup or dismissal',
    () async {
      expect(h.app.needsBackup, isTrue);
      h.clock.advance(const Duration(minutes: 1));
      final backup = await h.app.backups.export();
      await h.app.backups.markBackedUp(backup.madeAt);
      expect(h.app.needsBackup, isFalse);

      h.clock.advance(const Duration(minutes: 1));
      await h.app.accountActions.add(work, testAccount(3));
      expect(h.app.needsBackup, isTrue);
      h.clock.advance(const Duration(minutes: 1));
      await h.app.backups.dismissReminder();
      expect(h.app.needsBackup, isFalse);
    },
  );

  test('one reminder covers every vault', () async {
    await h.app.backups.markBackedUp(h.clock.now());
    h.clock.advance(const Duration(minutes: 1));
    await h.app.accountActions.add(work, testAccount(3));
    expect(h.app.needsBackup, isTrue);
    await h.app.backups.markBackedUp(h.clock.now());
    expect(h.app.needsBackup, isFalse);
  });

  test('a backup saved after the app locked still counts', () async {
    final backup = await h.app.backups.export();
    h.app.session.lock();
    await h.app.backups.markBackedUp(backup.madeAt);
    expect(await h.app.session.unlock(passphrase), isTrue);
    expect(h.app.needsBackup, isFalse);
  });

  test('recording a backup leaves the sealed vaults as they are', () async {
    final sealed = h.app.store.data;
    final backup = await h.app.backups.export();
    await h.app.backups.markBackedUp(backup.madeAt);
    await h.app.backups.dismissReminder();
    expect(h.app.store.data, sealed);
    expect(h.app.store.backup.savedAt, backup.madeAt);
  });

  group('saving a backup', () {
    test('saves the file and records it', () async {
      expect(h.app.needsBackup, isTrue);
      expect(await h.app.backups.saveBackup(), isTrue);
      final MapEntry(key: name, value: text) = h.saver.files.entries.single;
      expect(name, endsWith('.anon'));
      expect(VaultCrypto.envelopeId(text), VaultCrypto.backupId);
      expect(h.app.needsBackup, isFalse);
    });

    test('a cancelled save records nothing', () async {
      h.saver.cancel = true;
      expect(await h.app.backups.saveBackup(), isFalse);
      expect(h.saver.files, isEmpty);
      expect(h.app.needsBackup, isTrue);
    });

    test('the app stays unlocked while the dialog covers it', () async {
      await h.app.updateSettings(h.app.settings.copyWith(lockOnLeave: true));
      h.saver.onSave = h.app.session.autoLock.hidden;
      expect(await h.app.backups.saveBackup(), isTrue);
      expect(h.app.isUnlocked, isTrue);
    });
  });
}
