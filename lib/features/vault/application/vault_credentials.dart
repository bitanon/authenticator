import 'dart:typed_data';

import '../../../shared/errors.dart';
import '../../unlock/data/secure_key_store.dart';
import '../data/vault_crypto.dart';
import '../data/vault_store.dart';
import '../domain/vault.dart';
import 'passphrase_wait.dart';
import 'vault_session.dart';

/// Checks a vault's passphrase, or the key cached for its biometric unlock,
/// against its stored envelope, and keeps the wait after wrong
/// passphrases. Call each check inside the store's queue, so guesses can't
/// run side by side.
class VaultCredentials {
  VaultCredentials(this.store, this.keys, this.changed, this.now);

  final VaultStore store;
  final SecureKeyStore keys;
  final void Function() changed;
  final DateTime Function() now;

  /// Opens vault [id] with its cached key, after the biometric check that
  /// reading it asks for. Null when the vault has no biometric unlock or
  /// the check fails. A key that is gone, or no longer opens the vault, is
  /// forgotten, which turns biometric unlock off.
  Future<DecryptedVault?> openWithCachedKey(String id) async {
    if (!store.activeRecord(id).biometric) return null;
    final Uint8List? key;
    try {
      key = await keys.readKey(id);
    } catch (_) {
      return null; // A cancelled or failed biometric check.
    }
    if (key == null || key.length != VaultCrypto.keyLength) {
      // Gone, such as after the device's biometrics changed, or damaged.
      if (key != null) wipeKey(key);
      await _forgetKey(id);
      return null;
    }
    try {
      return VaultCrypto.open(store.blob(id), key, expectedId: id);
    } on AppError catch (error) {
      wipeKey(key);
      if (!identical(error, AppError.wrongCredential)) rethrow;
      await _forgetKey(id);
      return null;
    }
  }

  /// Opens the stored envelope of vault [id] with [passphrase]. A wrong
  /// passphrase makes the vault wait before the next check.
  Future<DecryptedVault> checkPassphrase(String id, String passphrase) async {
    final tries = store.activeRecord(id).wrongTries;
    final left = PassphraseWait.timeLeft(tries, now());
    if (left > PassphraseWait.max) {
      // The clock was set back. Wait no longer than the longest wait.
      await _saveWrongTries(id, (
        count: tries!.count,
        until: now().add(PassphraseWait.max),
      ));
    }
    if (left > Duration.zero) throw AppError.tooManyTries;
    try {
      final data = await VaultCrypto.openWithCredential(
        store.blob(id),
        passphrase,
        expectedId: id,
      );
      if (tries != null) await _saveWrongTries(id, null);
      return data;
    } on AppError catch (error) {
      if (identical(error, AppError.wrongCredential)) {
        await _saveWrongTries(id, PassphraseWait.failed(tries, now()));
        changed();
      }
      rethrow;
    }
  }

  /// Keeps [tries] in vault [id]'s record. A save that fails loses only
  /// the wait.
  Future<void> _saveWrongTries(String id, WrongTries? tries) async {
    final record = store.record(id);
    if (record == null) return;
    try {
      await store.commitCatalog(
        store.catalog.withRecord(record.withWrongTries(tries)),
      );
    } catch (_) {
      // Storage is unavailable, or another window saved first.
    }
  }

  /// Opens vault [id] with [passphrase], or when it is null with the key
  /// cached for biometric unlock, after a biometric check. Throws what [checkPassphrase] throws, or
  /// [AppError.biometricNotPassed] or [AppError.biometricStopped].
  Future<DecryptedVault> checkCredential(String id, String? passphrase) async {
    if (passphrase != null) return checkPassphrase(id, passphrase);
    final wasOn = store.activeRecord(id).biometric;
    final data = await openWithCachedKey(id);
    if (data != null) return data;
    // Off now, though on before the check: its key was forgotten.
    throw wasOn && store.record(id)?.biometric == false
        ? AppError.biometricStopped
        : AppError.biometricNotPassed;
  }

  /// How long vault [id] waits before checking another passphrase.
  Duration waitFor(String id) {
    final left = PassphraseWait.timeLeft(store.record(id)?.wrongTries, now());
    return left > PassphraseWait.max ? PassphraseWait.max : left;
  }

  /// The key cached for vault [id], or null when the biometric check fails
  /// or is cancelled.
  Future<Uint8List?> readKey(String id) async {
    try {
      return await keys.readKey(id);
    } catch (_) {
      // A cancelled or failed biometric check.
      return null;
    }
  }

  /// Removes a cached key that no longer opens its vault.
  Future<void> _forgetKey(String id) async {
    try {
      await keys.clear(id);
    } catch (_) {
      // The flag below stops the key from being used.
    }
    final record = store.record(id);
    if (record == null) return;
    await store.commitCatalog(
      store.catalog.withRecord(record.copyWith(biometric: false)),
    );
    changed();
  }
}
