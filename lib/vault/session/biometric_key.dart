import 'dart:typed_data';

import '../../models/lock_state.dart';
import '../crypto/vault_crypto.dart';
import '../storage/secure_key_store.dart';
import '../storage/vault_store.dart';
import 'vault_session.dart';

/// The one key cached for biometric unlock, and the setting that says it
/// is there. Both change together here, so they never disagree. Call each
/// method inside the store's queue.
class BiometricKey {
  BiometricKey(this.store, this.keys, this.changed);

  final VaultStore store;
  final SecureKeyStore keys;
  final void Function() changed;

  /// Whether biometric unlock is on.
  bool get enabled => store.lock.biometric;

  /// The cached key, after the biometric check that reading it asks for.
  /// Null when biometric unlock is off or the check fails or is cancelled.
  /// A key that is gone, such as after the device's biometrics changed, or
  /// damaged, is forgotten.
  Future<Uint8List?> read() async {
    if (!enabled) return null;
    final Uint8List? key;
    try {
      key = await keys.readKey();
    } catch (_) {
      return null; // A cancelled or failed biometric check.
    }
    if (key != null && key.length == VaultCrypto.keyLength) return key;
    if (key != null) wipeKey(key);
    await forget();
    return null;
  }

  /// Whether the cached key is [expected], after a biometric check. A key
  /// that isn't is forgotten, as unlocking with it would.
  Future<bool> matches(Uint8List expected) =>
      // A lock during the prompt wipes the session's key, so compare a copy.
      withKeyCopy(expected, (copy) async {
        final key = await read();
        if (key == null) return false;
        final same = sameKey(key, copy);
        wipeKey(key);
        if (!same) await forget();
        return same;
      });

  /// Caches [key] after one biometric check, which proves the check works,
  /// and leaves the setting to the caller. Throws when the check fails.
  Future<void> enroll(Uint8List key) => keys.enroll(key);

  /// Caches [key] after one biometric check and turns biometric unlock on.
  /// Throws when the check fails.
  Future<void> turnOn(Uint8List key) async {
    await keys.enroll(key);
    await _commit(store.lock.withBiometric(true));
  }

  /// Puts [key] in place of the cached one, such as after a passphrase
  /// change, which only Android checks. Turns biometric unlock off when
  /// that fails.
  Future<void> replace(Uint8List key) async {
    try {
      await keys.saveKey(key);
    } catch (_) {
      await forget();
    }
  }

  /// Removes the cached key and turns biometric unlock off. With [endWait],
  /// for a passphrase just checked, the same save ends the wait after wrong
  /// passphrases.
  Future<void> forget({bool endWait = false}) async {
    try {
      await keys.clear();
    } catch (_) {
      // The setting below stops the key from being used.
    }
    var next = store.lock.withBiometric(false);
    if (endWait) next = next.withWrongTries(null);
    if (next != store.lock) await _commit(next);
  }

  Future<void> _commit(LockState next) async {
    await store.commit(lock: next);
    changed();
  }
}
