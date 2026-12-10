import '../../models/app_error.dart';
import '../../models/lock_state.dart';
import '../crypto/vault_crypto.dart';
import '../storage/vault_store.dart';
import 'biometric_key.dart';
import 'passphrase_wait.dart';
import 'vault_session.dart';

/// Checks the passphrase, or the key cached for biometric unlock, and keeps
/// the wait after wrong passphrases. Call each check inside the store's
/// queue, so guesses can't run side by side.
class VaultCredentials {
  VaultCredentials(this.store, this.biometric, this.changed, this.now);

  final VaultStore store;
  final BiometricKey biometric;
  final void Function() changed;
  final DateTime Function() now;

  /// The stored vaults. Throws [AppError.staleRevision] when there are none,
  /// such as after another window set the app aside.
  String get _data => store.data ?? (throw AppError.staleRevision);

  /// Opens the stored vaults with the cached key, after the biometric check
  /// that reading it asks for. Null when biometric unlock is off or the
  /// check fails. A key that is gone, or no longer opens the vaults, is
  /// forgotten, which turns biometric unlock off, and throws
  /// [AppError.biometricStopped].
  Future<OpenedEnvelope?> openWithCachedKey() async {
    if (!biometric.enabled) return null;
    final key = await biometric.read();
    if (key == null) {
      // Reading forgets a key that is gone, which turns biometric unlock off.
      if (!biometric.enabled) throw AppError.biometricStopped;
      return null;
    }
    try {
      return VaultCrypto.open(_data, key, expectedId: VaultCrypto.dataId);
    } on AppError catch (error) {
      wipeKey(key);
      if (!identical(error, AppError.wrongCredential)) rethrow;
      await biometric.forget();
      throw AppError.biometricStopped;
    }
  }

  /// Opens the stored vaults with [passphrase], to unlock them.
  Future<OpenedEnvelope> checkPassphrase(String passphrase) => _check(
    () => VaultCrypto.openWithCredential(
      _data,
      passphrase,
      expectedId: VaultCrypto.dataId,
    ),
  );

  /// Checks [passphrase] while the app is unlocked, by comparing the key it
  /// makes with the key of [open], without decrypting the vaults again. A
  /// right passphrase ends the wait after wrong ones, unless [endWait] is
  /// false: the caller then ends it in its own save, so one save does both.
  Future<void> confirm(
    String passphrase,
    VaultSession open, {
    bool endWait = true,
  }) => withKeyCopy(
    open.key,
    (expected) => _check(endWait: endWait, () async {
      final key = await VaultCrypto.deriveKey(passphrase, open.salt);
      final same = sameKey(key, expected);
      wipeKey(key);
      if (!same) throw AppError.wrongCredential;
    }),
  );

  /// Runs [check] unless the app is waiting after wrong passphrases. A
  /// wrong passphrase makes it wait before the next check.
  Future<T> _check<T>(Future<T> Function() check, {bool endWait = true}) async {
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
      final result = await check();
      if (tries != null && endWait) await _saveWrongTries(null);
      return result;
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
}
