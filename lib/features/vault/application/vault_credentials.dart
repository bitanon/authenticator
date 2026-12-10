import 'dart:typed_data';

import '../../../shared/errors.dart';
import '../../unlock/data/secure_key_store.dart';
import '../data/vault_crypto.dart';
import '../data/vault_store.dart';
import '../domain/lock_state.dart';
import 'passphrase_wait.dart';
import 'vault_session.dart';

/// Checks the passphrase, or the key cached for biometric unlock, against
/// the stored vaults, and keeps the wait after wrong passphrases. Call each
/// check inside the store's queue, so guesses can't run side by side.
class VaultCredentials {
  VaultCredentials(this.store, this.keys, this.changed, this.now);

  final VaultStore store;
  final SecureKeyStore keys;
  final void Function() changed;
  final DateTime Function() now;

  /// The stored vaults. Throws [AppError.staleRevision] when there are none,
  /// such as after another window set the app aside.
  String get _data => store.data ?? (throw AppError.staleRevision);

  /// Opens the stored vaults with the cached key, after the biometric check
  /// that reading it asks for. Null when biometric unlock is off or the
  /// check fails. A key that is gone, or no longer opens the vaults, is
  /// forgotten, which turns biometric unlock off.
  Future<OpenedEnvelope?> openWithCachedKey() async {
    if (!store.lock.biometric) return null;
    final Uint8List? key;
    try {
      key = await keys.readKey();
    } catch (_) {
      return null; // A cancelled or failed biometric check.
    }
    if (key == null || key.length != VaultCrypto.keyLength) {
      // Gone, such as after the device's biometrics changed, or damaged.
      if (key != null) wipeKey(key);
      await forgetKey();
      return null;
    }
    try {
      return VaultCrypto.open(_data, key, expectedId: VaultCrypto.dataId);
    } on AppError catch (error) {
      wipeKey(key);
      if (!identical(error, AppError.wrongCredential)) rethrow;
      await forgetKey();
      return null;
    }
  }

  /// Opens the stored vaults with [passphrase]. A wrong passphrase makes
  /// the app wait before the next check.
  Future<OpenedEnvelope> checkPassphrase(String passphrase) async {
    final tries = store.lock.wrongTries;
    final left = PassphraseWait.timeLeft(tries, now());
    if (left > PassphraseWait.max) {
      // The clock was set back. Wait no longer than the longest wait.
      await _saveWrongTries((
        count: tries!.count,
        until: now().add(PassphraseWait.max),
      ));
    }
    if (left > Duration.zero) throw AppError.tooManyTries;
    try {
      final opened = await VaultCrypto.openWithCredential(
        _data,
        passphrase,
        expectedId: VaultCrypto.dataId,
      );
      if (tries != null) await _saveWrongTries(null);
      return opened;
    } on AppError catch (error) {
      if (identical(error, AppError.wrongCredential)) {
        await _saveWrongTries(PassphraseWait.failed(tries, now()));
        changed();
      }
      rethrow;
    }
  }

  /// Keeps [tries] in the lock state. A save that fails loses only the
  /// wait.
  Future<void> _saveWrongTries(WrongTries? tries) async {
    try {
      await store.commit(lock: store.lock.withWrongTries(tries));
    } catch (_) {
      // Storage is unavailable, or another window saved first.
    }
  }

  /// How long the app waits before checking another passphrase.
  Duration get wait {
    final left = PassphraseWait.timeLeft(store.lock.wrongTries, now());
    return left > PassphraseWait.max ? PassphraseWait.max : left;
  }

  /// The cached key, or null when the biometric check fails or is
  /// cancelled.
  Future<Uint8List?> readKey() async {
    try {
      return await keys.readKey();
    } catch (_) {
      // A cancelled or failed biometric check.
      return null;
    }
  }

  /// Removes the cached key and turns biometric unlock off, such as when
  /// the key no longer opens the vaults. Call it inside the store's queue.
  Future<void> forgetKey() async {
    try {
      await keys.clear();
    } catch (_) {
      // The flag below stops the key from being used.
    }
    if (!store.lock.biometric) return;
    await store.commit(lock: store.lock.withBiometric(false));
    changed();
  }
}
