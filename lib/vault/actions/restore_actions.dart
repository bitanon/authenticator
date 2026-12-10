import 'dart:typed_data';

import '../../models/app_error.dart';
import '../../models/lock_state.dart';
import '../../models/vault_data.dart';
import '../crypto/vault_crypto.dart';
import '../rules/restore_rules.dart';
import '../rules/vault_rules.dart';
import '../session/session_controller.dart';
import '../session/vault_session.dart';
import '../storage/backup_bundle.dart';

/// Restoring from a backup: open it with the app's key or the passphrase
/// it was saved under, choose what to do with each vault, then
/// [applyRestore].
class RestoreActions {
  RestoreActions(this.session, this.now, this.newId);

  final SessionController session;
  final DateTime Function() now;
  final String Function() newId;

  /// Opens [text] with the app's key, when the backup was saved under the
  /// passphrase the app has now. Null when it wasn't, or while the app is
  /// locked: ask for the passphrase then. Throws [AppError.unsupportedFile]
  /// when the file isn't a backup, before anything is asked.
  OpenedBackup? openWithAppKey(String text) {
    final salt = VaultCrypto.saltOf(text, expectedId: VaultCrypto.backupId);
    final open = session.current;
    if (open == null || !sameKey(salt, open.salt)) return null;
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
    if (!session.store.hasData) return _firstRun(backup, choices);
    return session.withSession((open) async {
      final (data, result) = _apply(open.data, backup, choices);
      if (result.vaults > 0) {
        await session.save(open, data, accountsChanged: true);
      }
      return result;
    });
  }

  Future<RestoreResult> _firstRun(
    OpenedBackup backup,
    Map<String, RestoreChoice> choices,
  ) async {
    final (data, result) = _apply(VaultData.empty, backup, choices);
    if (result.vaults == 0) return result;
    // Copies: the wizard wipes the backup's key when it closes.
    await session.begin(
      () async => (
        VaultSession(
          Uint8List.fromList(backup.key),
          Uint8List.fromList(backup.salt),
          data,
        ),
        LockState.initial,
      ),
    );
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

/// A backup file opened for restoring, with the key that opened it. Call
/// [dispose] when done, to wipe the key.
class OpenedBackup {
  OpenedBackup(this.key, this.salt, this.entries);

  final Uint8List key;
  final Uint8List salt;
  final List<RestoreEntry> entries;

  void dispose() => wipeKey(key);
}
