import '../../models/app_error.dart';
import '../../models/vault_data.dart';
import '../../models/vault_record.dart';
import '../rules/vault_rules.dart';
import '../session/session_controller.dart';
import '../session/vault_session.dart';

/// Changes to whole vaults: creating, renaming, the color and Archived
/// vaults. Each change is saved as one revision. None changes an account,
/// so none shows the backup reminder.
class VaultActions {
  VaultActions(this.session, this.now, this.newId);

  final SessionController session;
  final DateTime Function() now;
  final String Function() newId;

  /// Adds an empty vault called [name] and returns its ID.
  Future<String> create(String name) => session.withSession((open) async {
    final trimmed = name.trim();
    _checkName(open.data, trimmed);
    final record = VaultRecord(id: newId(), name: trimmed, createdAt: now());
    await session.save(
      open,
      open.data.adding(Vault(record, emptyContents)),
      accountsChanged: false,
    );
    return record.id;
  });

  Future<void> rename(String id, String name) => _change(id, (vault, data) {
    _checkName(data, name.trim(), except: id);
    return vault.copyWith(name: name.trim());
  });

  /// Gives vault [id] the color at [index] in the vault palette.
  Future<void> setColor(String id, int index) async {
    if (index < 0) throw const AppError.invalidInput('Choose a color');
    await _change(id, (vault, _) => vault.copyWith(color: index));
  }

  /// Moves vault [id] to Archived vaults. Its accounts are kept, still
  /// encrypted, until it is restored or deleted forever.
  Future<void> archive(String id) =>
      _change(id, (vault, _) => vault.withArchivedAt(now()));

  /// Brings vault [id] back from Archived vaults, renamed if its name is
  /// now taken, and returns the name it came back under.
  Future<String> restore(String id) => session.withSession((open) async {
    final data = open.data;
    final vault = data.byId(id);
    if (vault == null || !vault.record.isArchived) {
      throw AppError.staleRevision;
    }
    final name = uniqueVaultName(vault.record.name, data.namesInUse());
    final record = vault.record.copyWith(name: name).withArchivedAt(null);
    await session.save(
      open,
      data.withVault(vault.withRecord(record)),
      accountsChanged: false,
    );
    return name;
  });

  /// Removes vault [id] from Archived vaults for good. A vault in use is
  /// never removed.
  Future<void> deleteForever(String id) => session.withSession((open) async {
    if (open.data.byId(id)?.record.isArchived != true) return;
    await session.save(open, open.data.without(id), accountsChanged: false);
  });

  /// Saves the record of vault [id], in use, as [change] makes it.
  Future<void> _change(
    String id,
    VaultRecord Function(VaultRecord vault, VaultData data) change,
  ) => session.withSession((VaultSession open) async {
    final data = open.data;
    final vault = data.inUse(id);
    final next = change(vault.record, data);
    if (next == vault.record) return;
    await session.save(
      open,
      data.withVault(vault.withRecord(next)),
      accountsChanged: false,
    );
  });

  /// Throws [AppError.invalidInput] unless [name] suits a vault, compared
  /// with the other vaults in use.
  static void _checkName(VaultData data, String name, {String? except}) {
    final error = validateVaultName(
      name,
      existing: data.namesInUse(except: except),
    );
    if (error != null) throw AppError.invalidInput(error);
  }
}
