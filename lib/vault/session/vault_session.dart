import 'dart:typed_data';

import '../../models/vault_data.dart';
import '../crypto/vault_crypto.dart';
import '../storage/vault_codec.dart';

/// The unlocked app: the key made from the passphrase, its salt and every
/// vault, decrypted.
final class VaultSession {
  VaultSession(this.key, this.salt, VaultData data) : _data = data.frozen();

  final Uint8List key;
  final Uint8List salt;
  VaultData _data;

  /// Derives a key for [passphrase] under a fresh salt.
  static Future<VaultSession> create(
    String passphrase, {
    required VaultData data,
  }) async {
    final salt = VaultCrypto.newSalt();
    return VaultSession(
      await VaultCrypto.deriveKey(passphrase, salt),
      salt,
      data,
    );
  }

  /// Reads the opened envelope of the app's vaults. Wipes its key when the
  /// contents can't be read.
  factory VaultSession.open(OpenedEnvelope opened) {
    try {
      return VaultSession(
        opened.key,
        opened.salt,
        VaultCodec.decode(opened.json),
      );
    } catch (_) {
      wipeKey(opened.key);
      rethrow;
    }
  }

  VaultData get data => _data;
  set data(VaultData next) => _data = next.frozen(since: _data);

  /// Seals [next], or the current vaults, for storage.
  String seal([VaultData? next]) => VaultCrypto.seal(
    VaultCodec.encode(next ?? _data),
    key,
    salt,
    VaultCrypto.dataId,
  );

  /// Overwrites the key so a lock leaves no usable copy behind.
  void wipe() => wipeKey(key);
}

/// Overwrites [key] once it is no longer needed.
void wipeKey(Uint8List key) => key.fillRange(0, key.length, 0);

/// Runs [use] with a copy of [key], wiped afterwards. A lock wipes the
/// session's key, so take a copy before a wait such as a biometric prompt.
Future<T> withKeyCopy<T>(
  Uint8List key,
  Future<T> Function(Uint8List copy) use,
) async {
  final copy = Uint8List.fromList(key);
  try {
    return await use(copy);
  } finally {
    wipeKey(copy);
  }
}

/// Compares two keys in time that doesn't depend on where they differ.
bool sameKey(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}
