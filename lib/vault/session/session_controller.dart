import '../../models/app_error.dart';
import '../../models/lock_state.dart';
import '../../models/vault_data.dart';
import '../crypto/vault_crypto.dart';
import '../storage/secure_key_store.dart';
import '../storage/vault_store.dart';
import 'auto_lock.dart';
import 'biometric_key.dart';
import 'vault_credentials.dart';
import 'vault_session.dart';

/// The unlocked app: unlocking and locking it, saving changes to its
/// vaults, the wait after wrong passphrases, the access re-check and,
/// through [autoLock], the auto-lock deadline.
class SessionController {
  /// Locks the app whenever [store] reloads after another window's save,
  /// because its vaults may be out of date then.
  SessionController(this.store, SecureKeyStore keys, this.changed, this.now)
    : biometric = BiometricKey(store, keys, changed) {
    credentials = VaultCredentials(store, biometric, changed, now);
    store.onReload = lock;
    autoLock = AutoLock(() => store.settings, now, lock);
  }

  final VaultStore store;

  /// Tells the UI that something it shows changed.
  final void Function() changed;
  final DateTime Function() now;

  /// The key cached for biometric unlock, and its setting.
  final BiometricKey biometric;

  /// The passphrase and biometric checks, with the wrong-passphrase wait.
  late final VaultCredentials credentials;

  /// How long a checked passphrase or biometric check covers sensitive
  /// actions.
  static const gracePeriod = Duration(seconds: 60);

  VaultSession? _current;
  int _epoch = 0;
  DateTime? _verifiedAt;
  late final AutoLock autoLock;

  VaultSession? get current => _current;

  /// Every vault while the app is unlocked, or null while it is locked.
  VaultData? get data => _current?.data;

  /// Changes on every lock, so work started before it can tell.
  int get epoch => _epoch;

  /// Queues [action] for the session that is open now. Throws
  /// [AppError.sessionChanged] if the app locked first.
  Future<T> withSession<T>(Future<T> Function(VaultSession open) action) {
    final open = _current;
    return store.queue(() {
      ensure(open);
      return action(open!);
    });
  }

  /// Throws [AppError.sessionChanged] unless [open] is still the open
  /// session. Check again after each wait, before using its key.
  void ensure(VaultSession? open) {
    if (open == null || !identical(open, _current)) {
      throw AppError.sessionChanged;
    }
  }

  /// Saves [next] as the vaults of [open], sealed as one revision. Every
  /// save says whether [accountsChanged]: such a change is recorded here,
  /// for the backup reminder. Call it inside [withSession].
  Future<void> save(
    VaultSession open,
    VaultData next, {
    required bool accountsChanged,
  }) async {
    final saved = accountsChanged ? _changed(next) : next;
    await store.commit(data: open.seal(saved));
    open.data = saved;
    changed();
  }

  /// [data] marked as changed now, so the backup reminder shows.
  VaultData _changed(VaultData data) => data.copyWith(changedAt: now());

  /// Stores the app's first vaults and unlocks the app with them, unless it
  /// locked meanwhile. [create] makes the session and the lock state to
  /// store; it runs in the store's queue once no passphrase is set, and
  /// this throws [AppError.staleRevision] when one is, such as by another
  /// window. When the save fails, the session is wiped and a key cached
  /// for it is forgotten.
  Future<void> begin(Future<(VaultSession, LockState)> Function() create) {
    final start = _epoch;
    return store.queue(() async {
      if (store.hasData) throw AppError.staleRevision;
      final (created, lock) = await create();
      try {
        await store.commit(lock: lock, data: created.seal());
      } catch (_) {
        created.wipe();
        if (lock.biometric) await biometric.forget();
        rethrow;
      }
      if (_epoch == start) {
        open(created);
      } else {
        created.wipe();
        changed();
      }
    });
  }

  /// Unlocks the app with [passphrase]. Returns false when a lock, or
  /// [stillRequested], cancelled it meanwhile. Throws
  /// [AppError.wrongCredential] or [AppError.tooManyTries].
  Future<bool> unlock(String passphrase, {bool Function()? stillRequested}) {
    final start = _epoch;
    return store.queue(() async {
      final opened = await credentials.checkPassphrase(passphrase);
      return _adopt(opened, start, stillRequested);
    });
  }

  /// Unlocks the app with the key cached for biometric unlock. Reading the
  /// key makes the system ask for biometrics. Returns false when the check
  /// fails. A key that is gone, or no longer opens the vaults, is
  /// forgotten, which turns biometric unlock off, and throws
  /// [AppError.biometricStopped].
  Future<bool> unlockWithCachedKey({bool Function()? stillRequested}) {
    final start = _epoch;
    return store.queue(() async {
      final opened = await credentials.openWithCachedKey();
      if (opened == null) return false;
      return _adopt(opened, start, stillRequested);
    });
  }

  bool _adopt(
    OpenedEnvelope opened,
    int start,
    bool Function()? stillRequested,
  ) {
    final next = VaultSession.open(opened);
    if (_epoch != start || stillRequested?.call() == false) {
      next.wipe();
      return false;
    }
    open(next);
    return true;
  }

  /// How long the app waits before checking another passphrase.
  Duration get wait => credentials.wait;

  /// Whether a sensitive action may go ahead without the passphrase: within
  /// [gracePeriod] of the last check, or after a biometric check. A cached
  /// key that no longer fits is forgotten, as unlocking with it would. When
  /// this returns false, ask for the passphrase and call
  /// [confirmPassphrase].
  Future<bool> verifyAccess() async {
    final open = _current;
    ensure(open);
    final verified = _verifiedAt;
    if (verified != null) {
      final since = now().difference(verified);
      if (!since.isNegative && since < gracePeriod) return true;
    }
    if (!biometric.enabled) return false;
    // A lock before this runs wipes the key, which must not count as a key
    // that no longer fits.
    final same = await store.queue(
      () async =>
          identical(open, _current) && await biometric.matches(open!.key),
    );
    if (!same || !identical(open, _current)) return false;
    _verifiedAt = now();
    return true;
  }

  /// Checks [passphrase] and starts the grace period. Throws
  /// [AppError.wrongCredential] or [AppError.tooManyTries].
  Future<void> confirmPassphrase(String passphrase) =>
      withSession((open) async {
        await credentials.confirm(passphrase, open);
        if (identical(open, _current)) _verifiedAt = now();
      });

  /// Makes [next] the open session, wiping the one it replaces. The user
  /// has just proved access, so the grace period starts.
  void open(VaultSession next) {
    final previous = _current;
    if (!identical(previous, next)) previous?.wipe();
    _current = next;
    _verifiedAt = now();
    autoLock.start();
    changed();
  }

  /// Seals the vaults under [fresh] in place of [old] after a passphrase
  /// change, and makes [fresh] the open session at once, so no later save
  /// seals them under the old key. [biometric] sets biometric unlock. The
  /// current passphrase was just checked, so the same save ends the wait
  /// after wrong ones, and the vaults count as changed: older backups open
  /// only with the old passphrase. Call it inside [withSession]. Wipes
  /// [fresh] when [old] was locked meanwhile or the save fails.
  Future<void> rekey(
    VaultSession old,
    VaultSession fresh, {
    required bool biometric,
  }) async {
    try {
      ensure(old);
      fresh.data = _changed(fresh.data);
      await store.commit(
        lock: store.lock.withWrongTries(null).withBiometric(biometric),
        data: fresh.seal(),
      );
    } catch (_) {
      fresh.wipe();
      rethrow;
    }
    _current = fresh;
    old.wipe();
    changed();
  }

  /// Locks the app and cancels unlocks still waiting.
  void lock() {
    _epoch++;
    final open = _current;
    _current = null;
    autoLock.stop();
    _verifiedAt = null;
    open?.wipe();
    changed();
  }

  /// Wipes the key without telling the UI, which is going away.
  void dispose() {
    _current?.wipe();
    _current = null;
  }
}
