import 'package:material_ui/material_ui.dart' show immutable;

import '../../../shared/errors.dart';
import '../../accounts/domain/account.dart';
import '../../accounts/domain/account_merge.dart';
import 'vault.dart';

/// An account in a vault's trash. It stays there until it is restored or
/// deleted forever.
typedef TrashedAccount = ({Account account, DateTime deletedAt});

/// What a vault holds: its accounts, the credential fingerprints of
/// accounts deleted from it, and its trash.
typedef VaultContents = ({
  List<Account> accounts,
  Set<String> deleted,
  List<TrashedAccount> trash,
});

const VaultContents emptyContents = (accounts: [], deleted: {}, trash: []);

/// Changes to what a vault holds. Each returns a new copy.
extension VaultContentsChanges on VaultContents {
  VaultContents copyWith({
    List<Account>? accounts,
    Set<String>? deleted,
    List<TrashedAccount>? trash,
  }) => (
    accounts: accounts ?? this.accounts,
    deleted: deleted ?? this.deleted,
    trash: trash ?? this.trash,
  );

  /// [added] at the end, with their deletion records cleared: adding an
  /// account is a deliberate choice.
  VaultContents adding(List<Account> added) => copyWith(
    accounts: [...accounts, ...added],
    deleted: deleted.difference(
      added.map(accountCredentialFingerprint).toSet(),
    ),
  );

  /// Without [account], with its deletion recorded.
  VaultContents removing(Account account) => copyWith(
    accounts: [
      for (final held in accounts)
        if (held.id != account.id) held,
    ],
    deleted: {...deleted, accountCredentialFingerprint(account)},
  );

  /// The trash without account [id].
  List<TrashedAccount> trashWithout(String id) => [
    for (final item in trash)
      if (item.account.id != id) item,
  ];
}

/// One vault: its record and what it holds.
@immutable
class Vault {
  const Vault(this.record, this.contents);

  final VaultRecord record;
  final VaultContents contents;

  String get id => record.id;
  String get name => record.name;

  Vault withRecord(VaultRecord next) => Vault(next, contents);
  Vault withContents(VaultContents next) => Vault(record, next);
}

/// Everything the passphrase protects: every vault, archived ones
/// included, and when they changed and were last backed up.
@immutable
class VaultData {
  const VaultData({
    this.vaults = const [],
    this.changedAt,
    this.backedUpAt,
    this.reminderDismissedAt,
  });

  static const empty = VaultData();

  /// The most vaults the app holds, archived ones included. Keep
  /// [AppError.tooManyVaults] in step.
  static const maxVaults = 128;

  final List<Vault> vaults;

  /// When an account, or the passphrase, last changed.
  final DateTime? changedAt;

  /// When the vaults were last saved in a backup.
  final DateTime? backedUpAt;

  /// When the backup reminder was last dismissed.
  final DateTime? reminderDismissedAt;

  /// The vaults in use, without those in Archived vaults.
  List<Vault> get active => [
    for (final vault in vaults)
      if (!vault.record.isArchived) vault,
  ];

  /// The names of the vaults in use, but vault [except], for checking a
  /// new name against.
  List<String> namesInUse({String? except}) => [
    for (final vault in active)
      if (vault.id != except) vault.name,
  ];

  /// Vault [vault] added at the end. Throws [AppError.tooManyVaults] past
  /// [maxVaults], and [AppError.staleRevision] when its ID is taken, such as
  /// by another window's change.
  VaultData adding(Vault vault) {
    if (vaults.length >= maxVaults) throw AppError.tooManyVaults;
    if (!isValidVaultId(vault.id) || byId(vault.id) != null) {
      throw AppError.staleRevision;
    }
    return copyWith(vaults: [...vaults, vault]);
  }

  List<Vault> get archived => [
    for (final vault in vaults)
      if (vault.record.isArchived) vault,
  ];

  Vault? byId(String id) => vaults.where((vault) => vault.id == id).firstOrNull;

  /// Vault [id] while it is in use. Throws [AppError.staleRevision] when it
  /// is gone or archived, such as after another window's change.
  Vault inUse(String id) => switch (byId(id)) {
    final vault? when !vault.record.isArchived => vault,
    _ => throw AppError.staleRevision,
  };

  /// Whether something changed since the last backup, and since the backup
  /// reminder was last dismissed.
  bool get needsBackup {
    final changed = changedAt;
    if (changed == null) return false;
    return [backedUpAt, reminderDismissedAt].nonNulls.every(changed.isAfter);
  }

  /// A copy with [vault] in place of the vault with its ID, or added at the
  /// end when there is none.
  VaultData withVault(Vault vault) => copyWith(
    vaults: vaults.any((item) => item.id == vault.id)
        ? [for (final item in vaults) item.id == vault.id ? vault : item]
        : [...vaults, vault],
  );

  /// A copy without vault [id].
  VaultData without(String id) => copyWith(
    vaults: [
      for (final vault in vaults)
        if (vault.id != id) vault,
    ],
  );

  VaultData copyWith({
    List<Vault>? vaults,
    DateTime? changedAt,
    DateTime? backedUpAt,
    DateTime? reminderDismissedAt,
  }) => VaultData(
    vaults: vaults ?? this.vaults,
    changedAt: changedAt ?? this.changedAt,
    backedUpAt: backedUpAt ?? this.backedUpAt,
    reminderDismissedAt: reminderDismissedAt ?? this.reminderDismissedAt,
  );

  /// A copy whose lists can't be changed, so a change always makes a new
  /// copy.
  VaultData frozen() => copyWith(
    vaults: List.unmodifiable([
      for (final vault in vaults) vault.withContents(_frozen(vault)),
    ]),
  );

  static VaultContents _frozen(Vault vault) => (
    accounts: List.unmodifiable(vault.contents.accounts),
    deleted: Set.unmodifiable(vault.contents.deleted),
    trash: List.unmodifiable(vault.contents.trash),
  );
}
