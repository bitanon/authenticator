import 'dart:typed_data';

import '../../accounts/domain/account.dart';
import '../../accounts/domain/account_merge.dart';
import '../../vault/application/vault_session.dart';
import '../../vault/domain/vault.dart';
import '../../vault/domain/vault_data.dart';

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
/// when the backup was opened.
class RestoreEntry {
  const RestoreEntry(this.source, this.local);

  final Vault source;
  final VaultRecord? local;

  String get id => source.id;
  String get name => source.record.name;
  List<RestoreMode> get modes => restoreModes(local);
  List<Account> get accounts => source.contents.accounts;

  /// The accounts [ids] picks, or all of them when it is null.
  List<Account> chosen(Set<String>? ids) => [
    for (final account in accounts)
      if (ids == null || ids.contains(account.id)) account,
  ];

  /// [current], this device's vault, with the chosen accounts merged in.
  /// Accounts it deleted stay out, and the backup's trash and deletion
  /// records are ignored.
  VaultContents mergeInto(
    VaultContents current,
    Set<String>? ids, {
    void Function(Account)? onDuplicate,
  }) {
    final incoming = [
      for (final account in chosen(ids))
        if (!current.deleted.contains(accountCredentialFingerprint(account)))
          account,
    ];
    return current.copyWith(
      accounts: mergeVaultAccounts(
        current.accounts,
        incoming,
        onDuplicate: onDuplicate,
      ),
    );
  }

  /// What a vault added from this entry holds: everything, trash included,
  /// or only the chosen accounts with an empty trash.
  VaultContents contentsFor(Set<String>? ids) => ids == null
      ? source.contents
      : source.contents.copyWith(accounts: chosen(ids), trash: const []);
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
