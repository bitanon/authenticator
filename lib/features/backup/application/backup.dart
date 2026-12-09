import 'dart:convert';
import 'dart:typed_data';

import '../../vault/application/vault_session.dart';
import '../../vault/data/vault_crypto.dart';
import '../../vault/domain/vault.dart';
import '../data/backup_zip.dart';

/// Accounts from an opened backup vault to merge into local vault [id].
typedef RestoredMerge = ({
  String id,
  VaultAccess target,
  VaultSession source,
  bool recoverDeleted,
});

/// The vault operations needed to export and restore a backup.
abstract interface class BackupBackend implements VaultAuthorizer {
  /// Every known vault.
  List<VaultRecord> get vaults;

  /// The stored revision number. A restore commits only against the revision
  /// it was prepared from.
  int get revision;

  /// Generates an id for a vault that is added as a separate copy.
  String Function() get newId;

  /// Metadata and encrypted blob of [id], or of every vault when it is omitted.
  Future<List<BackupVault>> backupSnapshot({String? id});

  /// Saves all [additions] and [merges] as one revision. Returns the number
  /// of incoming accounts skipped as duplicates of a destination account.
  /// Throws [StaleVaultRevision] when the vaults changed since
  /// [expectedRevision].
  Future<int> commitRestore(
    int expectedRevision,
    List<BackupVault> additions,
    List<RestoredMerge> merges,
  );
}

/// Packs a snapshot of all vaults into a ZIP encrypted with [password].
/// Each vault keeps its own passphrase inside the backup.
Future<Uint8List> exportAllVaults(BackupBackend app, String password) async =>
    BackupZip.encode(await app.backupSnapshot(), password);

/// How many vaults a restore opened, and how many incoming accounts were left
/// out because the destination already holds the same credential.
typedef RestoreResult = ({int vaults, int duplicates});

const _nothing = (vaults: 0, duplicates: 0);

/// Restores a ZIP of vaults or a standalone `.anon` vault file.
///
/// Every selected vault must open before anything is saved, and all changes
/// are committed as one revision. Dismissing a prompt cancels the restore.
///
/// A standalone file merges into [destination], or becomes a new vault when
/// there is none. With [openDestination] the destination must already be
/// unlocked. [verifyOnly] checks the file and credentials without saving.
/// [recoverDeleted] restores only the accounts the destination had deleted.
///
/// Throws [FormatException] when [credential] is wrong or the file is damaged.
Future<RestoreResult> restoreBackup({
  required BackupBackend app,
  required Uint8List bytes,
  required String credential,
  required bool isZip,
  required MergePrompts prompts,
  required bool Function() stillRequested,
  VaultRecord? destination,
  bool openDestination = false,
  bool verifyOnly = false,
  bool recoverDeleted = false,
  Future<bool> Function(List<VaultRecord>)? preview,
}) async {
  final revision = app.revision;
  final targets = {for (final vault in app.vaults) vault.id: vault};
  final List<BackupVault> sources;
  VaultSession? standalone;
  try {
    if (isZip) {
      sources = BackupZip.decode(bytes, credential);
    } else {
      final blob = utf8.decode(bytes);
      standalone = VaultSession.open(
        await VaultCrypto.openWithCredential(blob, credential),
      );
      sources = [
        BackupVault(
          record: VaultRecord(
            id: standalone.id,
            name: defaultVaultName,
            createdAt: DateTime.now(),
          ),
          blob: blob,
        ),
      ];
    }
  } catch (_) {
    throw const FormatException('Wrong credential or damaged backup');
  }
  if (isZip &&
      preview != null &&
      !await preview([for (final source in sources) source.record])) {
    return _nothing;
  }
  if (!stillRequested()) return _nothing;

  final collisions = [
    if (isZip && !verifyOnly)
      for (final source in sources)
        if (targets[source.record.id] case final target?)
          (source: source.record, target: target),
  ];
  final selected = collisions.isEmpty
      ? const <MergeChoice>[]
      : await prompts.chooseActions(collisions);
  if (selected == null ||
      selected.length != collisions.length ||
      !stillRequested()) {
    return _nothing;
  }
  final choices = {
    for (final (index, pair) in collisions.indexed)
      pair.source.id: selected[index],
  };

  final names = [for (final vault in app.vaults) vault.name];
  final additions = <BackupVault>[];
  final merges = <RestoredMerge>[];
  var opened = 0;

  for (final source in sources) {
    if (!stillRequested()) return _nothing;
    final record = source.record;
    final choice = choices[record.id];
    if (choice == MergeChoice.skip) continue;
    final target = verifyOnly
        ? null
        : isZip
        ? (choice == MergeChoice.merge ? targets[record.id] : null)
        : destination;

    VaultAccess? access;
    if (target != null) {
      access = openDestination
          ? await app.authorize(target.id)
          : await requestVaultAccess(app, prompts, target);
      if (access == null) return _nothing;
    }

    var session = standalone;
    if (session == null && access != null) {
      try {
        session = VaultSession.open(
          VaultCrypto.open(
            source.blob,
            access.session.key,
            expectedId: record.id,
          ),
        );
      } catch (_) {
        // The backup predates a passphrase change, so ask for its passphrase.
      }
    }
    if (session == null && stillRequested()) {
      await prompts.requestPassphrase(
        record,
        destination: false,
        verify: (passphrase) async {
          try {
            session = VaultSession.open(
              await VaultCrypto.openWithCredential(
                source.blob,
                passphrase,
                expectedId: record.id,
              ),
            );
            return true;
          } catch (_) {
            return false;
          }
        },
      );
    }
    final unlocked = session;
    if (unlocked == null || !stillRequested()) return _nothing;
    opened++;
    if (verifyOnly) continue;

    if (target != null && access != null) {
      merges.add((
        id: target.id,
        target: access,
        source: unlocked,
        recoverDeleted: recoverDeleted,
      ));
      continue;
    }
    final taken = targets.containsKey(record.id);
    final id = taken ? app.newId() : record.id;
    final name = sanitizedVaultName(record.name, existing: names);
    names.add(name);
    additions.add(
      BackupVault(
        record: VaultRecord(id: id, name: name, createdAt: record.createdAt),
        // A copy is sealed again because the envelope is bound to its ID.
        blob: taken ? unlocked.copyFor(id).encrypt() : source.blob,
      ),
    );
  }

  var duplicates = 0;
  if (!verifyOnly && opened > 0) {
    if (!stillRequested()) return _nothing;
    duplicates = await app.commitRestore(revision, additions, merges);
  }
  return (vaults: opened, duplicates: duplicates);
}
