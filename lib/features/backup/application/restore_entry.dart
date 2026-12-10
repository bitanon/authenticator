import 'dart:typed_data';

import '../../../shared/errors.dart';
import '../../accounts/domain/account.dart';
import '../../accounts/domain/account_merge.dart';
import '../../vault/application/vault_session.dart';
import '../../vault/data/vault_codec.dart';
import '../../vault/data/vault_crypto.dart';
import '../../vault/domain/vault.dart';
import '../data/backup_bundle.dart';

/// What to do with one vault from a backup.
enum RestoreMode {
  /// Add it under its own ID. Offered when this device has no vault with it.
  add,

  /// Merge its accounts into the vault in use with the same ID.
  merge,

  /// Add it under a new ID and a new name.
  copy,
  skip,
}

/// A mode and the accounts it covers: all of them when [accountIds] is null.
typedef RestoreChoice = ({RestoreMode mode, Set<String>? accountIds});

/// How many vaults a restore saved, and how many incoming accounts it left
/// out because the vault already held the same credential.
typedef RestoreResult = ({int vaults, int duplicates});

/// The modes offered for a backup vault, given this device's vault with the
/// same ID. A vault in Archived vaults can't be merged into.
List<RestoreMode> restoreModes(VaultRecord? local) => switch (local) {
  null => const [RestoreMode.add, RestoreMode.skip],
  _ when local.isArchived => const [RestoreMode.copy, RestoreMode.skip],
  _ => const [RestoreMode.merge, RestoreMode.copy, RestoreMode.skip],
};

/// One vault in an opened backup, and this device's vault with the same ID
/// once that is open too.
class RestoreEntry {
  RestoreEntry(this.source, this.local);

  final BackupVault source;

  /// This device's vault with the same ID, in use or archived, when the
  /// backup was opened.
  final VaultRecord? local;

  VaultSession? _vault;
  VaultSession? _local;

  /// Set by [wipe]. A vault that opens after it, such as when the wizard
  /// closed during a slow unlock, is wiped at once instead of kept.
  var _wiped = false;

  String get id => source.record.id;
  String get name => source.record.name;
  List<RestoreMode> get modes => restoreModes(local);

  /// Whether the backup's vault is open, so its accounts can be chosen.
  bool get isOpen => _vault != null;
  List<Account> get accounts => _vault?.accounts ?? const [];

  /// This device's vault contents, once opened for a merge. Use them to
  /// mark duplicates and the accounts it deleted.
  VaultPayload? get localPayload => _local?.payload;

  /// Whether a merge still needs this device's vault opened.
  bool get needsLocalPassphrase =>
      modes.contains(RestoreMode.merge) && _local == null;

  /// Takes this device's vault, opened, for a merge. The entry wipes it.
  void useLocal(VaultSession local) {
    if (_local == null && !_wiped) {
      _local = local;
    } else {
      local.wipe();
    }
  }

  /// Opens the backup's vault with this device's key for it, when
  /// [useLocal] gave one. The key doesn't fit when a passphrase changed
  /// since the backup. Returns whether the backup's vault is open.
  bool tryLocalKey() {
    final local = _local;
    if (_vault != null || local == null) return _vault != null;
    final opened = _openWithKey(source.blob, local.key);
    if (opened != null) _vault = opened;
    return opened != null;
  }

  /// Opens this device's vault, stored as [localBlob], with the key that
  /// opened the backup's vault. It fits when the passphrase hasn't changed
  /// since the backup. No passphrase is checked, so nothing counts as a
  /// wrong try. Returns whether this device's vault is open.
  bool tryBackupKeyOnLocal(String localBlob) {
    final vault = _vault;
    if (_local != null || vault == null) return _local != null;
    final opened = _openWithKey(localBlob, vault.key);
    if (opened != null) useLocal(opened);
    return opened != null;
  }

  /// [blob] opened with a copy of [key], or null when the key doesn't fit.
  VaultSession? _openWithKey(String blob, List<int> key) {
    final copy = Uint8List.fromList(key);
    try {
      return VaultSession.open(VaultCrypto.open(blob, copy, expectedId: id));
    } catch (error) {
      wipeKey(copy);
      if (identical(error, AppError.wrongCredential)) return null;
      rethrow;
    }
  }

  /// Opens the backup's vault with the passphrase it had then. Throws
  /// [AppError.wrongCredential].
  Future<void> openWithPassphrase(String passphrase) async {
    if (_vault != null) return;
    final opened = VaultSession.open(
      await VaultCrypto.openWithCredential(
        source.blob,
        passphrase,
        expectedId: id,
      ),
    );
    if (_vault == null && !_wiped) {
      _vault = opened;
    } else {
      opened.wipe();
    }
  }

  /// The accounts [ids] picks, or all of them when it is null. Throws
  /// [AppError.needsPassword] until the backup's vault is open.
  List<Account> chosen(Set<String>? ids) {
    final vault = _vault ?? (throw AppError.needsPassword);
    return [
      for (final account in vault.accounts)
        if (ids == null || ids.contains(account.id)) account,
    ];
  }

  /// This device's vault, stored now as [blob], with the chosen accounts
  /// merged in. Accounts it deleted stay out, and the backup's trash and
  /// deletion records are ignored. Throws [AppError.staleRevision] when
  /// [blob] no longer opens with the key, after a passphrase change.
  ({VaultPayload payload, String blob}) mergeInto(
    String blob,
    Set<String>? ids, {
    void Function(Account)? onDuplicate,
  }) {
    final into = _local ?? (throw AppError.needsPassword);
    final VaultPayload current;
    try {
      current = VaultCodec.decode(
        VaultCrypto.open(blob, into.key, expectedId: id).json,
      );
    } on AppError {
      throw AppError.staleRevision;
    }
    final incoming = [
      for (final account in chosen(ids))
        if (!current.deleted.contains(accountCredentialFingerprint(account)))
          account,
    ];
    final payload = (
      accounts: mergeVaultAccounts(
        current.accounts,
        incoming,
        onDuplicate: onDuplicate,
      ),
      deleted: current.deleted,
      trash: current.trash,
    );
    return (payload: payload, blob: into.seal(payload));
  }

  /// The envelope for this vault added under [newId]. Adding every account
  /// under the backup's own ID keeps the original envelope. Otherwise the
  /// chosen accounts are sealed again, with an empty trash when only some
  /// were chosen.
  String sealedAs(String newId, Set<String>? ids) {
    if (ids == null && newId == id) return source.blob;
    final vault = _vault ?? (throw AppError.needsPassword);
    final payload = ids == null
        ? vault.payload
        : (
            accounts: chosen(ids),
            deleted: vault.deleted,
            trash: const <TrashedAccount>[],
          );
    final copy = vault.copyFor(newId);
    try {
      return copy.seal(payload);
    } finally {
      copy.wipe();
    }
  }

  void wipe() {
    _wiped = true;
    _vault?.wipe();
    _local?.wipe();
  }
}

/// A backup file opened for restoring. Call [dispose] when done, to wipe the
/// keys it holds.
class OpenedBackup {
  OpenedBackup(this.entries);

  final List<RestoreEntry> entries;

  void dispose() {
    for (final entry in entries) {
      entry.wipe();
    }
  }
}
