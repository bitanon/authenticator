import 'dart:typed_data';

import '../../../shared/errors.dart';
import '../../vault/application/session_controller.dart';
import '../../vault/application/vault_session.dart';
import '../../vault/data/vault_store.dart';
import '../../vault/domain/lock_state.dart';
import '../../vault/domain/passphrase.dart';
import '../../vault/domain/vault.dart';
import '../../vault/domain/vault_data.dart';
import '../../vault/domain/vault_name.dart';
import '../data/secure_key_store.dart';

/// The app's one passphrase: setting it on first run, changing it, and
/// biometric unlock, which caches the key it makes.
class PassphraseActions {
  PassphraseActions(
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

  /// Sets the passphrase on first run, with one vault called
  /// [defaultVaultName], and unlocks the app. With [biometric], the key is
  /// cached for biometric unlock first, after one biometric check. Throws
  /// [AppError.biometricSetupFailed] when that check fails or is cancelled,
  /// and sets nothing.
  Future<void> setUp(String passphrase, {bool biometric = false}) {
    final start = session.epoch;
    return store.queue(() async {
      if (store.hasData) throw AppError.staleRevision;
      if (!meetsPassphraseRule(passphrase)) {
        throw const AppError.invalidInput(passphraseRule);
      }
      final record = VaultRecord(
        id: newId(),
        name: defaultVaultName,
        createdAt: now(),
      );
      final created = await VaultSession.create(
        passphrase,
        data: VaultData(vaults: [Vault(record, emptyContents)]),
      );
      if (biometric) {
        try {
          await keys.enroll(created.key);
        } on AppError {
          created.wipe();
          throw AppError.biometricSetupFailed;
        }
      }
      try {
        await session.begin(
          created,
          lock: LockState(biometric: biometric),
          start: start,
        );
      } catch (_) {
        if (biometric) await session.credentials.forgetKey();
        rethrow;
      }
    });
  }

  /// Turns on biometric unlock after one biometric check. Throws
  /// [AppError.biometricCheckFailed] when it doesn't pass.
  Future<void> enableBiometric() => session.withSession((open) async {
    // A lock during the prompt wipes the session key, so cache a copy.
    final key = Uint8List.fromList(open.key);
    try {
      await keys.enroll(key);
    } finally {
      wipeKey(key);
    }
    await _setBiometric(true);
  });

  /// Turns off biometric unlock once [passphrase] opens the vaults, and
  /// removes the cached key. Throws what
  /// [SessionController.checkPassphrase] throws.
  Future<void> disableBiometric(String passphrase) =>
      session.withSession((open) async {
        wipeKey((await session.checkPassphrase(passphrase)).key);
        session.ensure(open);
        await session.credentials.forgetKey();
      });

  /// Offers biometric unlock, once [requestConsent] agrees.
  Future<void> enrollBiometric(Future<bool> Function() requestConsent) async {
    final open = session.current;
    if (open == null || store.lock.biometric) return;
    if (!await requestConsent()) return;
    if (identical(open, session.current)) await enableBiometric();
  }

  /// Seals every vault again under [next], with a fresh salt, once
  /// [current] opens them. No biometric check stands in for [current].
  /// [biometric] turns biometric unlock on or off, or when null keeps it.
  /// The vaults count as changed, so the backup reminder shows: older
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
    wipeKey((await session.checkPassphrase(current)).key);
    session.ensure(old);
    final had = store.lock.biometric;
    final want = biometric ?? had;
    final fresh = await VaultSession.create(
      next,
      data: old.data.copyWith(changedAt: now()),
    );
    final key = Uint8List.fromList(fresh.key);
    try {
      await session.rekey(old, fresh, store.lock.withBiometric(want && had));
      if (!want) return await session.credentials.forgetKey();
      await _cacheKey(key, replace: had);
    } finally {
      wipeKey(key);
    }
  });

  /// Caches [key] with biometric unlock on, or turns it off when the check
  /// fails. A cached key is replaced, which only Android checks; a first
  /// one asks once everywhere, proving the check works.
  Future<void> _cacheKey(Uint8List key, {required bool replace}) async {
    try {
      await (replace ? keys.saveKey(key) : keys.enroll(key));
      if (!replace) await _setBiometric(true);
    } catch (_) {
      await session.credentials.forgetKey();
    }
  }

  Future<void> _setBiometric(bool enabled) async {
    await store.commit(lock: store.lock.withBiometric(enabled));
    changed();
  }
}
