import 'dart:math' show max;

import 'package:flutter/foundation.dart';

import '../features/accounts/domain/account.dart';
import '../features/backup/application/backup.dart';
import '../features/backup/data/backup_zip.dart';
import '../features/settings/data/security_preferences.dart';
import '../features/unlock/data/secure_key_store.dart';
import '../features/vault/application/vault_session.dart';
import '../features/vault/data/vault_crypto.dart';
import '../features/vault/data/vault_storage.dart';
import '../features/vault/domain/vault.dart';

/// Owns the vault catalog and the unlocked session. Every change is saved as
/// one revision holding the catalog and all encrypted vaults, so a write
/// either lands completely or not at all.
class AppController extends ChangeNotifier implements BackupBackend {
  final SecurityPreferences security;
  final VaultRepository repository;
  final SecureKeyStore keys;
  @override
  final String Function() newId;

  AppController({
    this.repository = const VaultRepository(),
    SecureKeyStore? keys,
    SecurityPreferences? security,
    String Function()? newId,
  }) : keys = keys ?? SecureKeyStore.instance,
       security = security ?? SecurityPreferences(),
       newId = newId ?? newVaultId;

  VaultRevision _revision = VaultRevision.empty;
  List<VaultRecord> _vaults = const [];
  String? _activeId;
  VaultSession? _session;
  bool _biometricEnabled = false;

  /// Invalidates pending unlocks and granted [VaultAccess] on lock, vault
  /// creation, or active-vault deletion.
  int _epoch = 0;

  @override
  List<VaultRecord> get vaults => List.unmodifiable(_vaults);
  @override
  int get revision => _revision.number;
  String? get activeId => _activeId;
  int get vaultCount => _vaults.length;
  bool get hasVaults => _vaults.isNotEmpty;
  bool get isUnlocked => _session != null;
  List<Account> get accounts => _session?.accounts ?? const [];
  int get count => accounts.length;
  bool get biometricEnabled => _biometricEnabled;

  VaultRecord? get activeVault =>
      _activeId == null ? null : vaultById(_activeId!);

  VaultRecord? vaultById(String id) {
    for (final v in _vaults) {
      if (v.id == id) return v;
    }
    return null;
  }

  VaultSession get _active => _session ?? (throw StateError('Vault is locked'));

  CatalogState get _catalog =>
      CatalogState(vaults: _vaults, activeId: _activeId);

  /// Serializes vault mutations so each one sees the result of the last.
  Future<void> _pending = Future.value();
  Future<T> _queue<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  /// Queues [action] for the session that is open now. It fails instead of
  /// running against a different vault if the session changes first.
  Future<T> _withSession<T>(Future<T> Function() action) {
    final session = _session;
    return _queue(() {
      if (session == null || !identical(session, _session)) {
        throw StateError('Vault session changed');
      }
      return action();
    });
  }

  void _setSession(VaultSession? next) {
    final previous = _session;
    if (!identical(previous, next)) previous?.wipe();
    _session = next;
  }

  Future<void> init() async {
    await security.load();
    _revision = await repository.load();
    _vaults = _revision.catalog.vaults;
    _activeId = _revision.catalog.activeId;
    notifyListeners();
  }

  /// Saves the next revision and adopts its catalog.
  Future<void> _commit(CatalogState state, Map<String, String> blobs) async {
    final next = VaultRevision(
      _revision.number + 1,
      state,
      Map.unmodifiable(blobs),
    );
    try {
      await repository.save(next);
    } on StaleVaultRevision {
      // Another writer got there first. Drop the session and reload.
      lock();
      await init();
      rethrow;
    }
    _revision = next;
    _vaults = state.vaults;
    _activeId = state.activeId;
  }

  Future<void> _saveBlob(String id, String blob) =>
      _commit(_catalog, {..._revision.blobs, id: blob});

  String _blob(String id) =>
      _revision.blobs[id] ?? (throw StateError('Missing vault data'));

  Future<bool> _safeEnabled(String id) async {
    try {
      return await keys.isEnabled(id);
    } catch (_) {
      return false;
    }
  }

  Future<void> createVault(String name, String passphrase) {
    final epoch = _epoch;
    return _queue(() async {
      final resolved = name.trim().isEmpty ? defaultVaultName : name.trim();
      final error = validateVaultName(
        resolved,
        existing: _vaults.map((v) => v.name),
      );
      if (error != null) throw ArgumentError(error);
      if (!isStrongPassphrase(passphrase)) {
        throw ArgumentError(passphraseRule);
      }
      final id = newId();
      if (!isValidVaultId(id) || _revision.blobs.containsKey(id)) {
        throw StateError('Vault id is unavailable');
      }
      final session = await VaultSession.create(id, passphrase);
      final record = VaultRecord(
        id: id,
        name: resolved,
        createdAt: DateTime.now(),
      );
      try {
        await _commit(
          CatalogState(vaults: [..._vaults, record], activeId: id),
          {..._revision.blobs, id: session.encrypt()},
        );
      } catch (_) {
        session.wipe();
        rethrow;
      }
      // A lock requested while the vault was being created still applies.
      if (epoch == _epoch) {
        _setSession(session);
      } else {
        session.wipe();
        _setSession(null);
      }
      _epoch++;
      _biometricEnabled = false;
      notifyListeners();
    });
  }

  Future<bool> unlock(
    String id,
    String passphrase, {
    bool Function()? stillRequested,
  }) => _unlock(
    id,
    (blob) => VaultCrypto.openWithCredential(blob, passphrase, expectedId: id),
    stillRequested,
  );

  /// Unlocks with the key cached for biometric unlock. Reading the key makes
  /// the operating system ask for biometrics.
  Future<bool> unlockWithCachedKey(
    String id, {
    bool Function()? stillRequested,
  }) => _unlock(id, (blob) async {
    if (!await keys.isEnabled(id)) return null;
    final key = await keys.readKey(id);
    return key == null ? null : VaultCrypto.open(blob, key, expectedId: id);
  }, stillRequested);

  Future<bool> _unlock(
    String id,
    Future<DecryptedVault?> Function(String blob) decrypt,
    bool Function()? stillRequested,
  ) {
    final startEpoch = _epoch;
    return _queue(() async {
      final blob = _revision.blobs[id];
      if (blob == null || vaultById(id) == null) return false;
      try {
        final data = await decrypt(blob);
        if (data == null) return false;
        final session = VaultSession.open(data);
        final enabled = await _safeEnabled(id);
        if (_epoch != startEpoch || stillRequested?.call() == false) {
          session.wipe();
          return false;
        }
        _setSession(session);
        _activeId = id;
        _biometricEnabled = enabled;
        notifyListeners();
        await _persistActive();
        return _epoch == startEpoch;
      } catch (_) {
        return false;
      }
    });
  }

  Future<void> _persistActive() async {
    if (_revision.catalog.activeId == _activeId) return;
    try {
      await _commit(_catalog, _revision.blobs);
    } catch (_) {
      // Unlock has already succeeded. Only the last-used selection may be stale.
    }
  }

  void lock() {
    _epoch++;
    _setSession(null);
    _biometricEnabled = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _setSession(null);
    super.dispose();
  }

  Future<bool> biometricEnabledFor(String id) => _safeEnabled(id);

  Future<void> cycleTimeout() async {
    await security.cycleTimeout();
    notifyListeners();
  }

  Future<void> toggleCodes() async {
    await security.toggleCodes();
    notifyListeners();
  }

  Future<void> setBiometricEnabled(bool enabled) => _withSession(() async {
    final session = _active;
    if (enabled) {
      await keys.saveKey(session.id, session.key);
      if (!identical(_session, session)) {
        await keys.clear(session.id);
        return;
      }
    } else {
      await keys.clear(session.id);
    }
    if (identical(_session, session)) _biometricEnabled = enabled;
    notifyListeners();
  });

  Future<void> enrollBiometric(Future<bool> Function() requestConsent) async {
    final session = _session;
    if (session == null || biometricEnabled || !await requestConsent()) return;
    if (identical(_session, session)) await setBiometricEnabled(true);
  }

  /// Whether [passphrase] opens the unlocked vault.
  Future<bool> confirmPassphrase(String passphrase) {
    final requested = _session;
    return _queue(() async {
      if (requested == null || !identical(_session, requested)) return false;
      try {
        await VaultCrypto.openWithCredential(
          _blob(requested.id),
          passphrase,
          expectedId: requested.id,
        );
        return identical(_session, requested);
      } catch (_) {
        return false;
      }
    });
  }

  /// Re-encrypts the unlocked vault under [next] with a fresh salt. Throws if
  /// [current] does not open it.
  Future<void> changePassphrase({
    required String current,
    required String next,
  }) => _withSession(() async {
    final old = _active;
    if (!isStrongPassphrase(next)) {
      throw ArgumentError(passphraseRule);
    }
    await VaultCrypto.openWithCredential(
      _blob(old.id),
      current,
      expectedId: old.id,
    );
    final session = await VaultSession.create(
      old.id,
      next,
      accounts: old.accounts,
      deleted: old.deleted,
    );
    try {
      if (!identical(_session, old)) throw StateError('Vault session changed');
      // Invalidate the old cached key before committing the new passphrase.
      if (biometricEnabled) {
        await keys.clear(old.id);
        _biometricEnabled = false;
        notifyListeners();
      }
      await _saveBlob(old.id, session.encrypt());
    } catch (_) {
      session.wipe();
      rethrow;
    }
    if (identical(_session, old)) {
      _setSession(session);
    } else {
      session.wipe();
    }
    notifyListeners();
  });

  Future<void> _save(List<Account> items, {Set<String>? deleted}) async {
    final session = _active;
    await _saveBlob(
      session.id,
      session.encrypt(accounts: items, deleted: deleted),
    );
    session.accounts = List.unmodifiable(items);
    if (deleted != null) session.deleted = Set.unmodifiable(deleted);
    notifyListeners();
  }

  /// The deletion history without [restored], or null when nothing changes.
  Set<String>? _withoutDeleted(Iterable<Account> restored) {
    final deleted = _active.deleted;
    final fingerprints = restored
        .map(accountCredentialFingerprint)
        .where(deleted.contains)
        .toSet();
    return fingerprints.isEmpty ? null : deleted.difference(fingerprints);
  }

  Future<void> addAccount(Account item) => _withSession(() async {
    if (accounts.any((a) => a.id == item.id)) return;
    await _save([...accounts, item], deleted: _withoutDeleted([item]));
  });

  Future<int> importAccounts(List<Account> items) => _withSession(() async {
    final added = newAccounts(accounts, items);
    if (added.isNotEmpty) {
      await _save([...accounts, ...added], deleted: _withoutDeleted(added));
    }
    return added.length;
  });

  Future<void> deleteAccount(Account item) => _withSession(() async {
    if (!accounts.any((account) => account.id == item.id)) return;
    await _save(
      accounts.where((a) => a.id != item.id).toList(),
      deleted: {..._active.deleted, accountCredentialFingerprint(item)},
    );
  });

  Future<void> saveEdit(
    String id, {
    required String issuer,
    required String label,
  }) => _withSession(() async {
    final index = accounts.indexWhere((account) => account.id == id);
    if (index < 0) return;
    final account = accounts[index];
    if (account.issuer == issuer && account.label == label) return;
    final updated = accounts.toList();
    updated[index] = account.copyWith(
      issuer: issuer,
      label: label,
      updatedAt: max(
        DateTime.now().millisecondsSinceEpoch,
        account.updatedAt + 1,
      ),
    );
    await _save(updated);
  });

  Future<void> renameVault(String id, String name) => _queue(() async {
    if (vaultById(id) == null) throw StateError('Missing vault');
    final others = _vaults.where((v) => v.id != id).map((v) => v.name);
    final error = validateVaultName(name, existing: others);
    if (error != null) throw ArgumentError(error);
    final next = [
      for (final v in _vaults) v.id == id ? v.copyWith(name: name.trim()) : v,
    ];
    await _commit(
      CatalogState(vaults: next, activeId: _activeId),
      _revision.blobs,
    );
    notifyListeners();
  });

  /// Deletes a vault after confirming [passphrase] opens it. Returns false
  /// when the passphrase is wrong or the vault is missing.
  Future<bool> deleteVault(String id, String passphrase) => _queue(() async {
    final blob = _revision.blobs[id];
    if (blob == null || vaultById(id) == null) return false;
    try {
      await VaultCrypto.openWithCredential(blob, passphrase, expectedId: id);
    } catch (_) {
      return false;
    }
    await _removeVault(id);
    return true;
  });

  @override
  Future<List<BackupVault>> backupSnapshot({String? id}) => _queue(() async {
    final records = id == null
        ? _vaults
        : [vaultById(id) ?? (throw StateError('Missing vault'))];
    return [
      for (final record in records)
        BackupVault(record: record, blob: _blob(record.id)),
    ];
  });

  @override
  Future<VaultAccess?> authorize(String id, {String? credential}) {
    final epoch = _epoch;
    return _queue(() async {
      final blob = _revision.blobs[id];
      if (epoch != _epoch || blob == null || vaultById(id) == null) return null;
      final session = _session;
      if (session != null && session.id == id) {
        return (session: session, epoch: epoch);
      }
      if (credential == null) return null;
      try {
        final opened = VaultSession.open(
          await VaultCrypto.openWithCredential(
            blob,
            credential,
            expectedId: id,
          ),
        );
        return epoch == _epoch ? (session: opened, epoch: epoch) : null;
      } catch (_) {
        return null;
      }
    });
  }

  /// Reads the stored vault again with the key from [access], so edits made
  /// since access was granted are kept. Throws if the access is stale or the
  /// passphrase changed in the meantime.
  VaultSession _reopen(VaultAccess access) {
    if (access.epoch != _epoch) throw const StaleVaultRevision();
    final id = access.session.id;
    return VaultSession.open(
      VaultCrypto.open(_blob(id), access.session.key, expectedId: id),
    );
  }

  /// Moves the accounts of [source] into [target] and removes the source
  /// vault in the same revision. Accounts the target deleted stay deleted.
  Future<void> mergeVaults({
    required VaultAccess source,
    required VaultAccess target,
  }) => _queue(() async {
    final targetId = target.session.id;
    if (source.session.id == targetId) {
      throw ArgumentError('Cannot merge a vault into itself');
    }
    final from = _reopen(source);
    final to = _reopen(target);
    final merged = mergeVaultAccounts(to.accounts, [
      for (final account in from.accounts)
        if (!to.deleted.contains(accountCredentialFingerprint(account)))
          account,
    ]);
    await _removeVault(
      from.id,
      replacement: (targetId, to.encrypt(accounts: merged)),
    );
    final open = _session;
    if (open != null && open.id == targetId) {
      open.accounts = List.unmodifiable(merged);
      notifyListeners();
    }
  });

  @override
  Future<int> commitRestore(
    int expectedRevision,
    List<BackupVault> additions,
    List<RestoredMerge> merges,
  ) => _queue(() async {
    if (expectedRevision != revision) throw const StaleVaultRevision();
    final next = [..._vaults];
    final blobs = {..._revision.blobs};
    for (final entry in additions) {
      final id = entry.record.id;
      if (blobs.containsKey(id) || VaultCrypto.envelopeId(entry.blob) != id) {
        throw const FormatException('Vault identity mismatch');
      }
      blobs[id] = entry.blob;
      next.add(entry.record);
    }
    final open = _session;
    List<Account>? openAccounts;
    Set<String>? openDeleted;
    var duplicateCount = 0;
    for (final merge in merges) {
      if (merge.target.session.id != merge.id) {
        throw const FormatException('Vault identity mismatch');
      }
      final current = _reopen(merge.target);
      final deleted = {...current.deleted};
      final combined = mergeVaultAccounts(
        current.accounts,
        [
          for (final account in merge.source.accounts)
            if (merge.recoverDeleted ==
                deleted.contains(accountCredentialFingerprint(account)))
              account,
        ],
        onDuplicate: (_) => duplicateCount++,
      );
      if (merge.recoverDeleted) {
        deleted.removeAll(combined.map(accountCredentialFingerprint));
      }
      blobs[merge.id] = current.encrypt(accounts: combined, deleted: deleted);
      if (open?.id == merge.id) {
        openAccounts = combined;
        openDeleted = deleted;
      }
    }
    await _commit(
      CatalogState(vaults: next, activeId: _activeId ?? next.firstOrNull?.id),
      blobs,
    );
    if (openAccounts != null &&
        openDeleted != null &&
        identical(open, _session)) {
      open!
        ..accounts = List.unmodifiable(openAccounts)
        ..deleted = Set.unmodifiable(openDeleted);
    }
    notifyListeners();
    return duplicateCount;
  });

  Future<void> _removeVault(String id, {(String, String)? replacement}) async {
    final deletingActive = _activeId == id;
    final remaining = _vaults.where((v) => v.id != id).toList();
    await keys.clear(id);
    if (deletingActive) _biometricEnabled = false;
    final blobs = {..._revision.blobs}..remove(id);
    if (replacement != null) blobs[replacement.$1] = replacement.$2;
    await _commit(
      CatalogState(
        vaults: remaining,
        activeId: deletingActive ? remaining.firstOrNull?.id : _activeId,
      ),
      blobs,
    );
    if (deletingActive) {
      _epoch++;
      _setSession(null);
    }
    notifyListeners();
  }
}
