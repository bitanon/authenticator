import 'package:authenticator/features/backup/data/backup_bundle.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

const backupPassword = 'Backup pass 3#';

void main() {
  late Harness h;
  late String personal;
  late String work;

  setUp(() async {
    h = await Harness.create();
    work = await h.createVault('Work');
    personal = await h.createVault('Personal');
    await h.app.accountActions.add(testAccount(1));
  });

  tearDown(() => h.dispose());

  test('a full backup holds the vaults in use, each as stored', () async {
    await h.app.vaultActions.trash(work, passphrase);
    final backup = await h.app.backups.exportAll(backupPassword);
    expect(backup.vaultIds, [personal]);
    final vaults = await BackupBundle.open(backup.text, backupPassword);
    expect(vaults.single.record.name, 'Personal');
    expect(vaults.single.blob, h.app.store.blob(personal));
  });

  test('a full backup needs a password that meets the rule', () async {
    await expectLater(
      h.app.backups.exportAll('short'),
      throwsA(isA<AppError>()),
    );
  });

  test('a vault backup is its stored envelope', () async {
    final backup = await h.app.backups.exportOpenVault();
    expect(backup.text, h.app.store.blob(personal));
    expect(backup.vaultIds, [personal]);
  });

  test(
    'the reminder shows after a change, until a backup or dismissal',
    () async {
      expect(h.app.vaultById(personal)!.needsBackup, isTrue);
      h.clock.advance(const Duration(minutes: 1));
      await h.app.backups.markBackedUp([personal]);
      expect(h.app.vaultById(personal)!.needsBackup, isFalse);

      h.clock.advance(const Duration(minutes: 1));
      await h.app.accountActions.add(testAccount(2));
      expect(h.app.vaultById(personal)!.needsBackup, isTrue);
      h.clock.advance(const Duration(minutes: 1));
      await h.app.backups.dismissReminder(personal);
      expect(h.app.vaultById(personal)!.needsBackup, isFalse);
    },
  );
}
