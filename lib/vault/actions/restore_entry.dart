import 'dart:typed_data';

import '../model/account.dart';
import '../model/account_merge.dart';
import '../model/vault.dart';
import '../model/vault_data.dart';
import '../session/vault_session.dart';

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

/// For a merge, which of a backup vault's accounts this device's vault
/// holds already, and which it deleted, by ID.
typedef MergeStatus = ({Set<String> held, Set<String> deleted});

/// One vault in an opened backup, and this device's vault with the same ID
/// when the backup was opened.
class RestoreEntry {
  RestoreEntry(this.source, this.local);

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

  VaultContents? _statusOf;
  MergeStatus? _status;

  /// Which accounts [current], this device's vault, holds already and
  /// which it deleted. Worked out once for each version of [current], since
  /// the wizard redraws on every choice.
  MergeStatus statusIn(VaultContents current) {
    final cached = _status;
    if (cached != null &&
        identical(_statusOf?.accounts, current.accounts) &&
        identical(_statusOf?.deleted, current.deleted)) {
      return cached;
    }
    _statusOf = current;
    return _status = (
      held: heldAccountIds(current.accounts, accounts),
      deleted: {
        for (final account in accounts)
          if (current.deleted.contains(accountCredentialFingerprint(account)))
            account.id,
      },
    );
  }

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
