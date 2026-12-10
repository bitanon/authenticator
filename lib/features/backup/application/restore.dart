import '../../../shared/errors.dart';
import '../../vault/application/session_controller.dart';
import '../../vault/application/vault_session.dart';
import '../../vault/data/vault_codec.dart';
import '../../vault/data/vault_crypto.dart';
import '../../vault/data/vault_store.dart';
import '../../vault/domain/vault.dart';
import '../../vault/domain/vault_name.dart';
import '../data/backup_bundle.dart';
import 'restore_entry.dart';

/// Restoring from a backup, in three stages: [openBackup], [unlockEntry] for
/// each vault whose accounts are chosen or merged, then [applyRestore].
class RestoreActions {
  RestoreActions(this.store, this.session, this.changed, this.now, this.newId);

  final VaultStore store;
  final SessionController session;
  final void Function() changed;
  final DateTime Function() now;
  final String Function() newId;

  /// Opens a backup file. A full backup opens with its [password]. A single
  /// vault opens with the open vault's key when they match, with its
  /// passphrase as [password], or with [biometric] with this device's key
  /// for it. Throws [AppError.needsPassword] when a password is needed, or
  /// [AppError.wrongCredential].
  Future<OpenedBackup> openBackup(
    String text, {
    String? password,
    bool biometric = false,
  }) async {
    final id = VaultCrypto.envelopeId(text);
    if (id == allVaultsId) {
      if (password == null) throw AppError.needsPassword;
      final vaults = await BackupBundle.open(text, password);
      return OpenedBackup([
        for (final vault in vaults)
          RestoreEntry(vault, store.record(vault.record.id)),
      ]);
    }
    final record = VaultRecord(
      id: id,
      name: defaultVaultName,
      createdAt: now(),
    );
    final opened = OpenedBackup([
      RestoreEntry(BackupVault(record: record, blob: text), store.record(id)),
    ]);
    try {
      final entry = opened.entries.single;
      if (biometric) {
        await unlockEntryWithBiometrics(entry);
      } else if (!await unlockEntry(entry, passphrase: password)) {
        throw AppError.needsPassword;
      }
      return opened;
    } catch (_) {
      opened.dispose();
      rethrow;
    }
  }

  /// Opens [entry]: with the open vault's key when it is the same vault,
  /// otherwise with [passphrase]. A vault in use with the same ID then
  /// opens with the backup's key when the passphrase hasn't changed since,
  /// for a merge; otherwise a merge asks for it. Returns false when
  /// [passphrase] is needed. Throws [AppError.wrongCredential] when it
  /// doesn't open.
  Future<bool> unlockEntry(RestoreEntry entry, {String? passphrase}) async {
    final open = session.current;
    if (entry.needsLocalPassphrase && open != null && open.id == entry.id) {
      entry.useLocal(open.copyFor(open.id));
    }
    if (!entry.tryLocalKey()) {
      if (passphrase == null) return false;
      await entry.openWithPassphrase(passphrase);
    }
    final localBlob = store.blobs[entry.id];
    if (entry.needsLocalPassphrase && localBlob != null) {
      entry.tryBackupKeyOnLocal(localBlob);
    }
    return true;
  }

  /// Opens this device's vault matching [entry] with its [passphrase], or
  /// with biometrics when it is null, so [entry] can be merged into it.
  /// Throws what [SessionController.checkCredential] throws.
  Future<void> unlockLocal(RestoreEntry entry, String? passphrase) =>
      store.queue(() async {
        if (!entry.needsLocalPassphrase) return;
        entry.useLocal(
          VaultSession.open(
            await session.checkCredential(entry.id, passphrase),
          ),
        );
      });

  /// Opens [entry] with this device's key for the same vault, released by
  /// a biometric check. Throws [AppError.olderPassphrase] when the backup
  /// was made under another passphrase, or what
  /// [SessionController.checkCredential] throws.
  Future<void> unlockEntryWithBiometrics(RestoreEntry entry) async {
    await unlockLocal(entry, null);
    if (!entry.tryLocalKey()) throw AppError.olderPassphrase;
  }

  /// Saves [choices], keyed by entry ID, as one revision. Entries without a
  /// choice are skipped. Throws [AppError.needsPassword] when a choice needs
  /// an entry that isn't open, and [AppError.staleRevision] when the vaults
  /// changed in a way that no longer fits the choices.
  Future<RestoreResult> applyRestore(
    OpenedBackup backup,
    Map<String, RestoreChoice> choices,
  ) => store.queue(() async {
    final time = now();
    var catalog = store.catalog;
    final blobs = {...store.blobs};
    final names = [for (final record in catalog.activeVaults) record.name];
    final added = <VaultRecord>[];
    final merged = <String, VaultPayload>{};
    var vaults = 0;
    var duplicates = 0;
    for (final entry in backup.entries) {
      final choice = choices[entry.id];
      if (choice == null || choice.mode == RestoreMode.skip) continue;
      final local = store.record(entry.id);
      if (!restoreModes(local).contains(choice.mode)) {
        throw AppError.staleRevision;
      }
      vaults++;
      if (local != null && choice.mode == RestoreMode.merge) {
        final merge = entry.mergeInto(
          blobs[entry.id]!,
          choice.accountIds,
          onDuplicate: (_) => duplicates++,
        );
        blobs[entry.id] = merge.blob;
        merged[entry.id] = merge.payload;
        catalog = catalog.withRecord(local.copyWith(changedAt: time));
        continue;
      }
      final id = choice.mode == RestoreMode.add ? entry.id : newId();
      if (!isValidVaultId(id) || blobs.containsKey(id)) {
        // Another window added a vault with this ID since the choices.
        throw AppError.staleRevision;
      }
      blobs[id] = entry.sealedAs(id, choice.accountIds);
      final name = sanitizedVaultName(entry.name, existing: names);
      names.add(name);
      added.add(
        VaultRecord(
          id: id,
          name: name,
          createdAt: entry.source.record.createdAt,
        ),
      );
    }
    if (vaults == 0) return (vaults: 0, duplicates: 0);
    await store.commit(
      catalog.copyWith(vaults: [...catalog.vaults, ...added]),
      blobs,
    );
    final open = session.current;
    final payload = open == null ? null : merged[open.id];
    if (payload != null) open!.payload = payload;
    changed();
    return (vaults: vaults, duplicates: duplicates);
  });
}
