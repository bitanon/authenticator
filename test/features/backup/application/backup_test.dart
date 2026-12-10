import 'package:authenticator/features/backup/data/backup_bundle.dart';
import 'package:authenticator/features/vault/data/vault_crypto.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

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
      expect(h.app.data.needsBackup, isTrue);
      h.clock.advance(const Duration(minutes: 1));
      final backup = await h.app.backups.export();
      await h.app.backups.markBackedUp(backup.madeAt);
      expect(h.app.data.needsBackup, isFalse);

      h.clock.advance(const Duration(minutes: 1));
      await h.app.accountActions.add(work, testAccount(3));
      expect(h.app.data.needsBackup, isTrue);
      h.clock.advance(const Duration(minutes: 1));
      await h.app.backups.dismissReminder();
      expect(h.app.data.needsBackup, isFalse);
    },
  );

  test('one reminder covers every vault', () async {
    await h.app.backups.markBackedUp(h.clock.now());
    h.clock.advance(const Duration(minutes: 1));
    await h.app.accountActions.add(work, testAccount(3));
    expect(h.app.data.needsBackup, isTrue);
    await h.app.backups.markBackedUp(h.clock.now());
    expect(h.app.data.needsBackup, isFalse);
  });

  test('a backup saved after the app locked leaves the reminder', () async {
    final backup = await h.app.backups.export();
    h.app.session.lock();
    await h.app.backups.markBackedUp(backup.madeAt);
    expect(await h.app.session.unlock(passphrase), isTrue);
    expect(h.app.data.needsBackup, isTrue);
  });
}
