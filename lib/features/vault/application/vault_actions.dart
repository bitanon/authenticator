import 'dart:typed_data';

import '../../../shared/errors.dart';
import '../../unlock/data/secure_key_store.dart';
import '../data/vault_store.dart';
import '../domain/passphrase.dart';
import '../domain/vault.dart';
import '../domain/vault_name.dart';
import 'session_controller.dart';
import 'vault_session.dart';

/// Changes to whole vaults: creating, renaming, Archived vaults, the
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

  /// Gives vault [id] the color at [index] in the vault palette.
  Future<void> setColor(String id, int index) => store.queue(() async {
    if (index < 0) throw const AppError.invalidInput('Choose a color');
    final record = store.activeRecord(id);
    await store.commitCatalog(
      store.catalog.withRecord(record.copyWith(color: index)),
    );
    changed();
  });

  /// Moves vault [id] to Archived vaults, locking it first if it is open.
  /// Its data is kept, still encrypted, and so are its biometric key and
  /// setting, so biometric unlock works again once it is restored.
  Future<void> archive(String id) => store.queue(() async {
    final record = store.activeRecord(id);
    if (session.current?.id == id) session.lock();
    await store.commitCatalog(
      store.catalog.withRecord(record.withArchivedAt(now())),
    );
    changed();
  });

  /// Brings vault [id] back from Archived vaults, renamed if its name is
  /// now taken.
  Future<void> restore(String id) => store.queue(() async {
    final record = store.record(id);
    if (record == null || !record.isArchived) throw AppError.staleRevision;
    final name = uniqueVaultName(record.name, [
      for (final vault in store.catalog.activeVaults) vault.name,
    ]);
    await store.commitCatalog(
      store.catalog.withRecord(
        record.copyWith(name: name).withArchivedAt(null),
      ),
    );
    changed();
  });

  /// Removes vault [id] from Archived vaults for good, with its cached
  /// biometric key. A vault in use is never removed.
  Future<void> deleteForever(String id) => store.queue(() async {
    if (!store.records.any((vault) => vault.id == id && vault.isArchived)) {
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
    await _clearKey(id);
    changed();
  });

  /// Turns on biometric unlock for the open vault, after one biometric
  /// check. Throws [AppError.biometricCheckFailed] when it doesn't pass.
  Future<void> enableBiometric() => session.withSession((open) async {
    // A lock during the prompt wipes the session key, so cache a copy.
    final key = Uint8List.fromList(open.key);
    try {
      await keys.enroll(open.id, key);
    } finally {
      wipeKey(key);
    }
    await _setBiometricFlag(open.id, true);
  });

  /// Turns off biometric unlock for the open vault once [passphrase] opens
  /// it, and removes the cached key. Throws what
  /// [SessionController.checkPassphrase] throws.
  Future<void> disableBiometric(String passphrase) =>
      session.withSession((open) async {
        wipeKey((await session.checkPassphrase(open.id, passphrase)).key);
        session.ensure(open);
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
  /// [current] opens it. No biometric check stands in for [current].
  /// [biometric] turns biometric unlock on or off, or when null keeps it.
  /// The vault counts as changed, so its backup reminder shows: older
  /// backups open only with [current].
  Future<void> changePassphrase({
    required String current,
    required String next,
    bool? biometric,
  }) => session.withSession((old) async {
    if (!meetsPassphraseRule(next)) {
      throw const AppError.invalidInput(passphraseRule);
    }
    if (next == current) throw const AppError.invalidInput(samePassphrase);
    wipeKey((await session.checkPassphrase(old.id, current)).key);
    session.ensure(old);
    final had = store.activeRecord(old.id).biometric;
    final want = biometric ?? had;
    final fresh = await VaultSession.create(old.id, next, payload: old.payload);
    if (!identical(old, session.current)) {
      fresh.wipe();
      throw AppError.sessionChanged;
    }
    final record = store
        .activeRecord(old.id)
        .copyWith(changedAt: now(), biometric: want && had);
    try {
      final blobs = {...store.blobs, old.id: fresh.seal()};
      await store.commit(store.catalog.withRecord(record), blobs);
    } catch (_) {
      fresh.wipe();
      rethrow;
    }
    // Swap keys at once, so no later save seals the vault under the old one.
    final key = Uint8List.fromList(fresh.key);
    session.replace(old, fresh);
    try {
      if (!want) return await _clearKey(old.id);
      await _cacheKey(old.id, key, replace: had);
    } finally {
      wipeKey(key);
    }
  });

  /// Caches [key] for vault [id] with biometric unlock on, or turns it off
  /// when the check fails. A cached key is replaced, which only Android
  /// checks; a first one asks once everywhere, proving the check works.
  Future<void> _cacheKey(
    String id,
    Uint8List key, {
    required bool replace,
  }) async {
    try {
      await (replace ? keys.saveKey(id, key) : keys.enroll(id, key));
      if (!replace) await _setBiometricFlag(id, true);
    } catch (_) {
      await _clearKey(id);
      if (replace) await _setBiometricFlag(id, false);
    }
  }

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
