import 'dart:typed_data';

import '../../../shared/errors.dart';
import '../../unlock/data/secure_key_store.dart';
import '../data/vault_crypto.dart';
import '../data/vault_store.dart';
import '../domain/vault.dart';
import 'auto_lock.dart';
import 'passphrase_wait.dart';
import 'vault_session.dart';

/// The open vault: unlocking and locking it, the wait after wrong
/// passphrases, the access re-check and, through [autoLock], the auto-lock
/// deadline.
class SessionController {
  /// Locks the open vault whenever [store] reloads after another window's
  /// save, because its contents may be out of date then.
  SessionController(this.store, this.keys, this.changed, this.now)
    : _wait = PassphraseWait(now) {
    store.onReload = lock;
    autoLock = AutoLock(() => store.catalog.settings, now, lock);
  }

  final VaultStore store;
  final SecureKeyStore keys;

  /// Tells the UI that something it shows changed.
  final void Function() changed;
  final DateTime Function() now;

  /// How long a checked passphrase or biometric check covers sensitive
  /// actions.
  static const gracePeriod = Duration(seconds: 60);

  VaultSession? _current;
  int _epoch = 0;
  DateTime? _verifiedAt;
  late final AutoLock autoLock;
  final PassphraseWait _wait;

  VaultSession? get current => _current;

  /// Changes on every lock, so work started before it can tell.
  int get epoch => _epoch;

  /// The record of the open vault.
  VaultRecord? get record => switch (_current) {
    final open? => store.record(open.id),
    null => null,
  };

  /// Queues [action] for the vault that is open now. Throws
  /// [AppError.sessionChanged] if it was locked or switched first.
  Future<T> withSession<T>(Future<T> Function(VaultSession open) action) {
    final open = _current;
    return store.queue(() {
      ensure(open);
      return action(open!);
    });
  }

  /// Throws [AppError.sessionChanged] unless [open] is still the open vault.
  /// Check again after each wait, before using its key.
  void ensure(VaultSession? open) {
    if (open == null || !identical(open, _current)) {
      throw AppError.sessionChanged;
    }
  }

  /// Opens vault [id] with [passphrase]. Returns false when a lock, or
  /// [stillRequested], cancelled it meanwhile. Throws
  /// [AppError.wrongCredential] or [AppError.tooManyTries].
  Future<bool> unlock(
    String id,
    String passphrase, {
    bool Function()? stillRequested,
  }) {
    final start = _epoch;
    return store.queue(() async {
      final data = await checkPassphrase(id, passphrase);
      return _adopt(data, start, stillRequested);
    });
  }

  /// Opens vault [id] with the key cached for biometric unlock. Reading the
  /// key makes the system ask for biometrics. Returns false when the check
  /// fails or there is no usable key. A key that is gone, or no longer
  /// opens the vault, is forgotten, which turns biometric unlock off.
  Future<bool> unlockWithCachedKey(
    String id, {
    bool Function()? stillRequested,
  }) {
    final start = _epoch;
    return store.queue(() async {
      final data = await _openWithCachedKey(id);
      if (data == null) return false;
      return _adopt(data, start, stillRequested);
    });
  }

  /// Opens vault [id] with its cached key, after the biometric check that
  /// reading it asks for. Null when the vault has no biometric unlock or
  /// the check fails. A key that is gone, or no longer opens the vault, is
  /// forgotten, which turns biometric unlock off.
  Future<DecryptedVault?> _openWithCachedKey(String id) async {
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

  Future<bool> _adopt(
    DecryptedVault data,
    int start,
    bool Function()? stillRequested,
  ) async {
    final next = VaultSession.open(data);
    if (_epoch != start || stillRequested?.call() == false) {
      next.wipe();
      return false;
    }
    open(next);
    final catalog = store.catalog;
    if (catalog.activeId != next.id) {
      try {
        await store.commitCatalog(catalog.copyWith(activeId: next.id));
      } on AppError {
        // Only the last-used choice wasn't saved. A reload locks the vault.
      }
    }
    return identical(next, _current);
  }

  /// Opens the stored envelope of vault [id] with [passphrase]. Call it
  /// inside the store's queue, so guesses can't run side by side. A wrong
  /// passphrase makes the vault wait before the next check.
  Future<DecryptedVault> checkPassphrase(String id, String passphrase) async {
    store.activeRecord(id);
    if (waitFor(id) > Duration.zero) throw AppError.tooManyTries;
    try {
      final data = await VaultCrypto.openWithCredential(
        store.blob(id),
        passphrase,
        expectedId: id,
      );
      _wait.succeeded(id);
      return data;
    } on AppError catch (error) {
      if (identical(error, AppError.wrongCredential)) {
        _wait.failed(id);
        changed();
      }
      rethrow;
    }
  }

  /// Opens vault [id] with [passphrase], or when it is null with the key
  /// cached for biometric unlock, after a biometric check. Call it inside
  /// the store's queue. Throws what [checkPassphrase] throws, or
  /// [AppError.biometricNotPassed] or [AppError.biometricStopped].
  Future<DecryptedVault> checkCredential(String id, String? passphrase) async {
    if (passphrase != null) return checkPassphrase(id, passphrase);
    final wasOn = store.activeRecord(id).biometric;
    final data = await _openWithCachedKey(id);
    if (data != null) return data;
    // Off now, though on before the check: its key was forgotten.
    throw wasOn && store.record(id)?.biometric == false
        ? AppError.biometricStopped
        : AppError.biometricNotPassed;
  }

  /// How long vault [id] waits before checking another passphrase.
  Duration waitFor(String id) => _wait.timeLeft(id);

  /// Whether a sensitive action may go ahead without the passphrase: within
  /// [gracePeriod] of the last check, or after a biometric check. When this
  /// returns false, ask for the passphrase and call [confirmPassphrase].
  Future<bool> verifyAccess() async {
    final open = _current;
    ensure(open);
    final verified = _verifiedAt;
    if (verified != null) {
      final since = now().difference(verified);
      if (!since.isNegative && since < gracePeriod) return true;
    }
    if (record?.biometric != true) return false;
    final key = await _readKey(open!.id);
    if (key == null) return false;
    final same = sameKey(key, open.key);
    wipeKey(key);
    if (!same || !identical(open, _current)) return false;
    _verifiedAt = now();
    return true;
  }

  /// Checks [passphrase] against the open vault and starts the grace period.
  /// Throws [AppError.wrongCredential] or [AppError.tooManyTries].
  Future<void> confirmPassphrase(String passphrase) =>
      withSession((open) async {
        final data = await checkPassphrase(open.id, passphrase);
        wipeKey(data.key);
        if (identical(open, _current)) _verifiedAt = now();
      });

  /// Makes [next] the open vault, wiping the one it replaces. The user has
  /// just proved access, so the grace period starts.
  void open(VaultSession next) {
    final previous = _current;
    if (!identical(previous, next)) previous?.wipe();
    _current = next;
    _verifiedAt = now();
    autoLock.start();
    changed();
  }

  /// Swaps in [next] for [old], such as after a passphrase change. When
  /// [old] was locked meanwhile, wipes [next] and returns false.
  bool replace(VaultSession old, VaultSession next) {
    if (!identical(old, _current)) {
      next.wipe();
      return false;
    }
    _current = next;
    old.wipe();
    changed();
    return true;
  }

  /// Closes the open vault and cancels unlocks still waiting.
  void lock() {
    _epoch++;
    final open = _current;
    _current = null;
    autoLock.stop();
    _verifiedAt = null;
    open?.wipe();
    changed();
  }

  /// Wipes the open vault's key without telling the UI, which is going away.
  void dispose() {
    _current?.wipe();
    _current = null;
  }

  Future<Uint8List?> _readKey(String id) async {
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
