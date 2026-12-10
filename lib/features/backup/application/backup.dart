import '../../../shared/errors.dart';
import '../../vault/data/vault_store.dart';
import '../../vault/domain/passphrase.dart';
import '../data/backup_bundle.dart';

/// The text of a backup file and the vaults it holds.
typedef BackupText = ({String text, List<String> vaultIds});

/// Making backups, and the reminder to make one. A backup always holds
/// every vault in use.
class BackupActions {
  BackupActions(this.store, this.changed, this.now);

  final VaultStore store;
  final void Function() changed;
  final DateTime Function() now;

  /// Seals every vault in use under [password]. Each vault keeps its own
  /// passphrase inside. The result is opened again before it is returned.
  Future<BackupText> exportAll(String password) async {
    if (!meetsPassphraseRule(password)) {
      throw const AppError.invalidInput(passphraseRule);
    }
    final records = store.catalog.activeVaults;
    if (records.isEmpty) {
      throw const AppError.invalidInput('There are no vaults to back up.');
    }
    final vaults = [
      for (final record in records)
        BackupVault(record: record, blob: store.blob(record.id)),
    ];
    return (
      text: await BackupBundle.seal(vaults, password),
      vaultIds: [for (final record in records) record.id],
    );
  }

  /// Records that vaults [ids] were saved in a backup just now.
  Future<void> markBackedUp(List<String> ids) => store.queue(() async {
    final time = now();
    var catalog = store.catalog;
    for (final id in ids) {
      if (store.record(id) case final record? when !record.isArchived) {
        catalog = catalog.withRecord(record.copyWith(backedUpAt: time));
      }
    }
    await store.commitCatalog(catalog);
    changed();
  });

  /// Hides the backup reminder of vault [id] until its accounts change
  /// again.
  Future<void> dismissReminder(String id) => store.queue(() async {
    final record = store.activeRecord(id);
    await store.commitCatalog(
      store.catalog.withRecord(record.copyWith(reminderDismissedAt: now())),
    );
    changed();
  });
}
