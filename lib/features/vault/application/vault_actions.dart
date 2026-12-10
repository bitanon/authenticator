import 'dart:typed_data';

import '../../../shared/errors.dart';
import '../../unlock/data/secure_key_store.dart';
import '../data/vault_store.dart';
import '../domain/passphrase.dart';
import '../domain/vault.dart';
import 'session_controller.dart';
import 'vault_session.dart';

/// Changes to whole vaults: creating, renaming, Deleted vaults, the
/// passphrase and biometric unlock. Each one is saved as one revision.
class VaultActions {
  VaultActions(
    this.store,
    this.session,
    this.keys,
    this.changed,
    this.now,
    this.newId,
  );

  final VaultStore store;
  final SessionController session;
  final SecureKeyStore keys;
  final void Function() changed;
  final DateTime Function() now;
  final String Function() newId;

  /// Creates a vault and opens it, unless a lock was asked for meanwhile.
  /// With [biometric], its key is cached for biometric unlock first, after
  /// one biometric check. Throws [AppError.biometricSetupFailed] when that
  /// check fails or is cancelled, and creates nothing.
  Future<void> create(
    String name,
    String passphrase, {
    bool biometric = false,
  }) {
    final start = session.epoch;
    return store.queue(() async {
      final resolved = name.trim().isEmpty ? defaultVaultName : name.trim();
      _checkName(resolved);
      if (!meetsPassphraseRule(passphrase)) {
        throw const AppError.invalidInput(passphraseRule);
      }
      final id = newId();
      if (!isValidVaultId(id) || store.blobs.containsKey(id)) {
        throw StateError('Vault ID is unavailable');
      }
      final created = await VaultSession.create(id, passphrase);
      if (biometric) {
        try {
          await keys.enroll(id, created.key);
        } on AppError {
          created.wipe();
          throw AppError.biometricSetupFailed;
        }
      }
      final record = VaultRecord(
        id: id,
        name: resolved,
        createdAt: now(),
        biometric: biometric,
      );
      try {
        await store.commit(
          store.catalog.copyWith(
            vaults: [...store.records, record],
            activeId: id,
          ),
          {...store.blobs, id: created.seal()},
        );
      } catch (_) {
        created.wipe();
        if (biometric) await _clearKey(id);
        rethrow;
      }
      if (session.epoch == start) {
        session.open(created);
      } else {
        created.wipe();
        changed();
      }
    });
  }

  Future<void> rename(String id, String name) => store.queue(() async {
    final record = store.activeRecord(id);
    _checkName(name, except: id);
    await store.commitCatalog(
      store.catalog.withRecord(record.copyWith(name: name.trim())),
    );
    changed();
  });

  /// Moves vault [id] to Deleted vaults once [passphrase] opens it, or with
  /// a null passphrase once a biometric check releases its key. Its data
  /// is kept, still encrypted, and its biometric key is removed. Throws
  /// what [SessionController.checkCredential] throws.
  Future<void> trash(String id, String? passphrase) => store.queue(() async {
    wipeKey((await session.checkCredential(id, passphrase)).key);
    if (session.current?.id == id) session.lock();
    final record = store.activeRecord(id).copyWith(biometric: false);
    await store.commitCatalog(
      store.catalog.withRecord(record.withDeletedAt(now())),
    );
    await _clearKey(id);
    changed();
  });

  /// Brings vault [id] back from Deleted vaults, renamed if its name is now
  /// taken.
  Future<void> restore(String id) => store.queue(() async {
    final record = store.record(id);
    if (record == null || !record.isDeleted) throw AppError.staleRevision;
    final name = uniqueVaultName(record.name, [
      for (final vault in store.catalog.activeVaults) vault.name,
    ]);
    await store.commitCatalog(
      store.catalog.withRecord(record.copyWith(name: name).withDeletedAt(null)),
    );
    changed();
  });

  /// Removes vault [id] from Deleted vaults for good. A vault in use is
  /// never removed.
  Future<void> deleteForever(String id) => store.queue(() async {
    if (!store.records.any((vault) => vault.id == id && vault.isDeleted)) {
      return;
    }
    await store.commit(
      store.catalog.copyWith(
        vaults: [
          for (final vault in store.records)
            if (vault.id != id) vault,
        ],
      ),
      {
        for (final entry in store.blobs.entries)
          if (entry.key != id) entry.key: entry.value,
      },
    );
    changed();
  });

  /// Caches the open vault's key for biometric unlock, after one biometric
  /// check, or removes it. Throws [AppError.biometricCheckFailed] when the
  /// check fails or is cancelled.
  /// Turns on biometric unlock for the open vault, after one biometric
  /// check. Throws [AppError.biometricCheckFailed] when it doesn't pass.
  Future<void> enableBiometric() => session.withSession((open) async {
    await keys.enroll(open.id, open.key);
    await _setBiometricFlag(open.id, true);
  });

  /// Turns off biometric unlock for the open vault once [passphrase] opens
  /// it, and removes the cached key. Throws what
  /// [SessionController.checkPassphrase] throws.
  Future<void> disableBiometric(String passphrase) =>
      session.withSession((open) async {
        wipeKey((await session.checkPassphrase(open.id, passphrase)).key);
        await _clearKey(open.id);
        await _setBiometricFlag(open.id, false);
      });

  /// Offers biometric unlock for the open vault, once [requestConsent]
  /// agrees.
  Future<void> enrollBiometric(Future<bool> Function() requestConsent) async {
    final open = session.current;
    if (open == null || (session.record?.biometric ?? false)) return;
    if (!await requestConsent()) return;
    if (identical(open, session.current)) await enableBiometric();
  }

  /// Seals the open vault again under [next], with a fresh salt, once
  /// [current] opens it, or with a null [current] once a biometric check
  /// releases its key. A cached biometric key is replaced, or removed if
  /// that fails.
  Future<void> changePassphrase({
    required String? current,
    required String next,
  }) => session.withSession((old) async {
    if (!meetsPassphraseRule(next)) {
      throw const AppError.invalidInput(passphraseRule);
    }
    wipeKey((await session.checkCredential(old.id, current)).key);
    final fresh = await VaultSession.create(old.id, next, payload: old.payload);
    try {
      await store.commit(store.catalog, {...store.blobs, old.id: fresh.seal()});
    } catch (_) {
      fresh.wipe();
      rethrow;
    }
    // Swap keys at once, so no later save seals the vault under the old one.
    final key = Uint8List.fromList(fresh.key);
    session.replace(old, fresh);
    if (!(store.record(old.id)?.biometric ?? false)) {
      wipeKey(key);
      return;
    }
    try {
      await keys.saveKey(old.id, key);
    } catch (_) {
      await _clearKey(old.id);
      await _setBiometricFlag(old.id, false);
    } finally {
      wipeKey(key);
    }
  });

  Future<void> _setBiometricFlag(String id, bool enabled) async {
    final record = store.activeRecord(id);
    await store.commitCatalog(
      store.catalog.withRecord(record.copyWith(biometric: enabled)),
    );
    changed();
  }

  Future<void> _clearKey(String id) async {
    try {
      await keys.clear(id);
    } catch (_) {
      // The record's flag is what allows a cached key to be used.
    }
  }

  /// Throws [AppError.invalidInput] unless [name] suits a vault, compared
  /// with the other vaults in use.
  void _checkName(String name, {String? except}) {
    final error = validateVaultName(
      name,
      existing: [
        for (final vault in store.catalog.activeVaults)
          if (vault.id != except) vault.name,
      ],
    );
    if (error != null) throw AppError.invalidInput(error);
  }
}
