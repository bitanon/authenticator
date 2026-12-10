import '../../../shared/errors.dart';
import '../../unlock/data/secure_key_store.dart';
import '../data/vault_crypto.dart';
import '../data/vault_store.dart';
import '../domain/vault.dart';
import 'auto_lock.dart';
import 'vault_credentials.dart';
import 'vault_session.dart';

/// The open vault: unlocking and locking it, the wait after wrong
/// passphrases, the access re-check and, through [autoLock], the auto-lock
/// deadline.
class SessionController {
  /// Locks the open vault whenever [store] reloads after another window's
  /// save, because its contents may be out of date then.
  SessionController(this.store, this.keys, this.changed, this.now)
    : credentials = VaultCredentials(store, keys, changed, now) {
    store.onReload = lock;
    autoLock = AutoLock(() => store.catalog.settings, now, lock);
  }

  final VaultStore store;
  final SecureKeyStore keys;

  /// Tells the UI that something it shows changed.
  final void Function() changed;
  final DateTime Function() now;

  /// The passphrase and biometric checks, with the wrong-passphrase wait.
  final VaultCredentials credentials;

  /// How long a checked passphrase or biometric check covers sensitive
  /// actions.
  static const gracePeriod = Duration(seconds: 60);

  VaultSession? _current;
  int _epoch = 0;
  DateTime? _verifiedAt;
  late final AutoLock autoLock;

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
      final data = await credentials.openWithCachedKey(id);
      if (data == null) return false;
      return _adopt(data, start, stillRequested);
    });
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
  /// inside the store's queue. A wrong passphrase makes the vault wait
  /// before the next check.
  Future<DecryptedVault> checkPassphrase(String id, String passphrase) =>
      credentials.checkPassphrase(id, passphrase);

  /// Opens vault [id] with [passphrase], or when it is null with the key
  /// cached for biometric unlock. Call it inside the store's queue.
  Future<DecryptedVault> checkCredential(String id, String? passphrase) =>
      credentials.checkCredential(id, passphrase);

  /// How long vault [id] waits before checking another passphrase.
  Duration waitFor(String id) => credentials.waitFor(id);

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
    final key = await credentials.readKey(open!.id);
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
}
