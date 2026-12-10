import 'package:material_ui/material_ui.dart' show immutable;

import 'account.dart';
import 'account_credential.dart';
import 'app_error.dart';
import 'vault_record.dart';

/// An account in a vault's Archived accounts. It stays there, encrypted,
/// until it is restored or deleted forever.
typedef ArchivedAccount = ({Account account, DateTime archivedAt});

/// What a vault holds: its accounts, the credential fingerprints of
/// accounts archived or deleted from it, and its archived accounts.
typedef VaultContents = ({
  List<Account> accounts,
  Set<String> deleted,
  List<ArchivedAccount> archived,
});

const VaultContents emptyContents = (accounts: [], deleted: {}, archived: []);

/// Changes to what a vault holds. Each returns a new copy.
extension VaultContentsChanges on VaultContents {
  VaultContents copyWith({
    List<Account>? accounts,
    Set<String>? deleted,
    List<ArchivedAccount>? archived,
  }) => (
    accounts: accounts ?? this.accounts,
    deleted: deleted ?? this.deleted,
    archived: archived ?? this.archived,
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

  /// The archived accounts without account [id].
  List<ArchivedAccount> archivedWithout(String id) => [
    for (final item in archived)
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
/// included, and when an account or the passphrase last changed.
@immutable
class VaultData {
  VaultData({this.vaults = const [], this.changedAt});

  static final empty = VaultData();

  /// The most vaults the app holds, archived ones included. Keep
  /// [AppError.tooManyVaults] in step.
  static const maxVaults = 128;

  final List<Vault> vaults;

  /// When an account, or the passphrase, last changed.
  final DateTime? changedAt;

  // Worked out once for each copy, since every screen reads them.

  /// The vaults in use, without those in Archived vaults.
  late final List<Vault> active = List.unmodifiable([
    for (final vault in vaults)
      if (!vault.record.isArchived) vault,
  ]);

  late final List<Vault> archived = List.unmodifiable([
    for (final vault in vaults)
      if (vault.record.isArchived) vault,
  ]);

  late final Map<String, Vault> _byId = {
    for (final vault in vaults) vault.id: vault,
  };

  /// The names of the vaults in use, but vault [except], for checking a
  /// new name against.
  /// The vaults in use other than vault [id], such as where an account
  /// can move.
  List<Vault> othersInUse(String id) => [
    for (final vault in active)
      if (vault.id != id) vault,
  ];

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

  Vault? byId(String id) => _byId[id];

  /// Vault [id] while it is in use. Throws [AppError.staleRevision] when it
  /// is gone or archived, such as after another window's change.
  Vault inUse(String id) => switch (byId(id)) {
    final vault? when !vault.record.isArchived => vault,
    _ => throw AppError.staleRevision,
  };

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

  VaultData copyWith({List<Vault>? vaults, DateTime? changedAt}) => VaultData(
    vaults: vaults ?? this.vaults,
    changedAt: changedAt ?? this.changedAt,
  );

  /// A copy whose lists can't be changed, so a change always makes a new
  /// copy. Vaults found in [since], frozen already, are kept as they are, so
  /// a save copies only the vaults it changed.
  VaultData frozen({VaultData? since}) {
    final kept = Set<Vault>.identity()..addAll(since?.vaults ?? const []);
    return copyWith(
      vaults: List.unmodifiable([
        for (final vault in vaults)
          kept.contains(vault) ? vault : vault.withContents(_frozen(vault)),
      ]),
    );
  }

  static VaultContents _frozen(Vault vault) => (
    accounts: List.unmodifiable(vault.contents.accounts),
    deleted: Set.unmodifiable(vault.contents.deleted),
    archived: List.unmodifiable(vault.contents.archived),
  );
}
