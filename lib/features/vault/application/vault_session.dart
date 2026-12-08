import 'dart:typed_data';

import '../../accounts/domain/account.dart';
import '../data/vault_codec.dart';
import '../data/vault_crypto.dart';

final class VaultSession {
  final Uint8List key;
  final Uint8List salt;
  List<Account> accounts;

  VaultSession(this.key, this.salt, List<Account> items)
    : accounts = List.unmodifiable(items);

  factory VaultSession.create(String pin, List<Account> items) {
    final salt = VaultCrypto.newSalt();
    return VaultSession(VaultCrypto.deriveKey(pin, salt), salt, items);
  }

  factory VaultSession.open(DecryptedVault data) =>
      VaultSession(data.key, data.salt, VaultCodec.decode(data.json));

  String encrypt(List<Account> items) =>
      VaultCrypto.encrypt(VaultCodec.encode(items), key, salt);
}
