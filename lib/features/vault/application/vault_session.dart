import 'dart:typed_data';

import '../../accounts/domain/account.dart';
import '../data/vault_codec.dart';
import '../data/vault_crypto.dart';

/// An unlocked vault: its key and decrypted contents.
final class VaultSession {
  VaultSession(this.id, this.key, this.salt, VaultPayload payload)
    : _payload = _frozen(payload);

  final String id;
  final Uint8List key;
  final Uint8List salt;
  VaultPayload _payload;

  /// Derives a key for [credential] under a fresh salt.
  static Future<VaultSession> create(
    String id,
    String credential, {
    VaultPayload payload = VaultCodec.empty,
  }) async {
    final salt = VaultCrypto.newSalt();
    return VaultSession(
      id,
      await VaultCrypto.deriveKey(credential, salt),
      salt,
      payload,
    );
  }

  /// Reads an opened envelope. Wipes its key when the contents can't be read.
  factory VaultSession.open(DecryptedVault data) {
    try {
      return VaultSession(
        data.id,
        data.key,
        data.salt,
        VaultCodec.decode(data.json),
      );
    } catch (_) {
      wipeKey(data.key);
      rethrow;
    }
  }

  VaultPayload get payload => _payload;
  set payload(VaultPayload next) => _payload = _frozen(next);

  List<Account> get accounts => _payload.accounts;

  /// Credential fingerprints of accounts deleted from this vault.
  Set<String> get deleted => _payload.deleted;

  /// Deleted accounts that can still be restored.
  List<TrashedAccount> get trash => _payload.trash;

  /// Seals [next], or the current contents, for storage.
  String seal([VaultPayload? next]) =>
      VaultCrypto.seal(VaultCodec.encode(next ?? _payload), key, salt, id);

  /// The same key and contents bound to another vault ID, with its own copy
  /// of the key.
  VaultSession copyFor(String newId, {VaultPayload? payload}) => VaultSession(
    newId,
    Uint8List.fromList(key),
    salt,
    payload ?? _payload,
  );

  /// Overwrites the key so a locked vault leaves no usable copy behind.
  void wipe() => wipeKey(key);

  static VaultPayload _frozen(VaultPayload payload) => (
    accounts: List.unmodifiable(payload.accounts),
    deleted: Set.unmodifiable(payload.deleted),
    trash: List.unmodifiable(payload.trash),
  );
}

/// Overwrites [key] once it is no longer needed.
void wipeKey(Uint8List key) => key.fillRange(0, key.length, 0);

/// Compares two keys in time that doesn't depend on where they differ.
bool sameKey(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}
