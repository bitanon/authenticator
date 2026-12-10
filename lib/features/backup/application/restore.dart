import 'dart:typed_data';

import '../../../shared/errors.dart';
import '../../vault/application/session_controller.dart';
import '../../vault/application/vault_session.dart';
import '../../vault/data/vault_crypto.dart';
import '../../vault/data/vault_store.dart';
import '../../vault/domain/lock_state.dart';
import '../../vault/domain/vault_data.dart';
import '../../vault/domain/vault_name.dart';
import '../data/backup_bundle.dart';
import 'restore_entry.dart';

/// Restoring from a backup: open it with the app's key or the passphrase
/// it was saved under, choose what to do with each vault, then
/// [applyRestore].
class RestoreActions {
  RestoreActions(this.store, this.session, this.now, this.newId);

  final VaultStore store;
  final SessionController session;
  final DateTime Function() now;
  final String Function() newId;

  /// Opens [text] with the app's key, when the backup was saved under the
  /// passphrase the app has now. Null when it wasn't, or while the app is
  /// locked: ask for the passphrase then. Throws [AppError.unsupportedFile]
  /// when the file isn't a backup.
  OpenedBackup? openWithAppKey(String text) {
    final open = session.current;
    if (open == null || !sameKey(VaultCrypto.saltOf(text), open.salt)) {
      return null;
    }
    final key = Uint8List.fromList(open.key);
    final OpenedEnvelope opened;
    try {
      opened = VaultCrypto.open(text, key, expectedId: VaultCrypto.backupId);
    } on AppError catch (error) {
      wipeKey(key);
      if (identical(error, AppError.wrongCredential)) return null;
      rethrow;
    }
    return _read(opened);
  }

  /// Opens [text] with the [passphrase] the app had when it was saved.
  /// Throws [AppError.wrongCredential] when it doesn't open, or
  /// [AppError.unsupportedFile] when the file isn't a backup.
  Future<OpenedBackup> openWithPassphrase(
    String text,
    String passphrase,
  ) async => _read(
    await VaultCrypto.openWithCredential(
      text,
      passphrase,
      expectedId: VaultCrypto.backupId,
    ),
  );

  OpenedBackup _read(OpenedEnvelope opened) {
    try {
      final data = session.data;
      return OpenedBackup(opened.key, opened.salt, [
        for (final vault in BackupBundle.decode(opened.json))
          RestoreEntry(vault, data?.byId(vault.id)?.record),
      ]);
    } catch (_) {
      wipeKey(opened.key);
      rethrow;
    }
  }

  /// Saves [choices], keyed by entry ID, as one revision. Entries without a
  /// choice are skipped. On first run, with no vaults yet, the restored
  /// vaults become the app's, under the passphrase the backup was saved
  /// with, and the app unlocks. Throws [AppError.staleRevision] when the
  /// vaults changed in a way that no longer fits the choices.
  Future<RestoreResult> applyRestore(
    OpenedBackup backup,
    Map<String, RestoreChoice> choices,
  ) {
    final start = session.epoch;
    return store.queue(() async {
      if (!store.hasData) return _firstRun(backup, choices, start);
      final open = session.current;
      session.ensure(open);
      final (data, result) = _apply(open!.data, backup, choices);
      if (result.vaults > 0) {
        await session.save(open, data.copyWith(changedAt: now()));
      }
      return result;
    });
  }

  Future<RestoreResult> _firstRun(
    OpenedBackup backup,
    Map<String, RestoreChoice> choices,
    int start,
  ) async {
    final (data, result) = _apply(VaultData.empty, backup, choices);
    if (result.vaults == 0) return result;
    final created = VaultSession(
      Uint8List.fromList(backup.key),
      Uint8List.fromList(backup.salt),
      data,
    );
    await session.begin(created, lock: LockState.initial, start: start);
    return result;
  }

  /// [data] with [choices] applied, and what changed.
  (VaultData, RestoreResult) _apply(
    VaultData data,
    OpenedBackup backup,
    Map<String, RestoreChoice> choices,
  ) {
    var vaults = 0;
    var duplicates = 0;
    for (final entry in backup.entries) {
      final choice = choices[entry.id];
      if (choice == null || choice.mode == RestoreMode.skip) continue;
      final local = data.byId(entry.id);
      if (!restoreModes(local?.record).contains(choice.mode)) {
        throw AppError.staleRevision;
      }
      vaults++;
      if (local != null && choice.mode == RestoreMode.merge) {
        final merged = entry.mergeInto(
          local.contents,
          choice.accountIds,
          onDuplicate: (_) => duplicates++,
        );
        data = data.withVault(local.withContents(merged));
        continue;
      }
      // Under its own ID or a new one, and a name not in use. An ID taken
      // since the choices, such as by another window, throws.
      final record = entry.source.record.copyWith(
        id: choice.mode == RestoreMode.add ? entry.id : newId(),
        name: sanitizedVaultName(entry.name, existing: data.namesInUse()),
      );
      data = data.adding(Vault(record, entry.contentsFor(choice.accountIds)));
    }
    return (data, (vaults: vaults, duplicates: duplicates));
  }
}
