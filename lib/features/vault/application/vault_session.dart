import 'dart:typed_data';

import '../../accounts/domain/account.dart';
import '../data/vault_crypto.dart';
import '../domain/vault.dart';

/// An unlocked vault: its key and decrypted contents.
final class VaultSession {
  final String id;
  final Uint8List key;
  final Uint8List salt;
  List<Account> accounts;

  /// Credential fingerprints of accounts deleted from this vault.
  Set<String> deleted;

  VaultSession(
    this.id,
    this.key,
    this.salt,
    List<Account> accounts, {
    Set<String> deleted = const {},
  }) : accounts = List.unmodifiable(accounts),
       deleted = Set.unmodifiable(deleted);

  /// Derives a key for [credential] under a fresh salt.
  static Future<VaultSession> create(
    String id,
    String credential, {
    List<Account> accounts = const [],
    Set<String> deleted = const {},
  }) async {
    final salt = VaultCrypto.newSalt();
    return VaultSession(
      id,
      await VaultCrypto.deriveKey(credential, salt),
      salt,
      accounts,
      deleted: deleted,
    );
  }

  factory VaultSession.open(DecryptedVault data) {
    final payload = VaultCodec.decode(data.json);
    return VaultSession(
      data.id,
      data.key,
      data.salt,
      payload.accounts,
      deleted: payload.deleted,
    );
  }

  /// The same contents and key, bound to another vault ID.
  VaultSession copyFor(String newId) =>
      VaultSession(newId, key, salt, accounts, deleted: deleted);

  /// Seals [accounts] and [deleted], defaulting to the current contents.
  String encrypt({List<Account>? accounts, Set<String>? deleted}) =>
      VaultCrypto.seal(
        VaultCodec.encode(accounts ?? this.accounts, deleted ?? this.deleted),
        key,
        salt,
        id,
      );

  /// Overwrites the key so a locked vault leaves no usable copy behind.
  void wipe() => key.fillRange(0, key.length, 0);
}

/// Proof that a vault was opened while the controller was at [epoch]. Writes
/// that present stale access are rejected.
typedef VaultAccess = ({VaultSession session, int epoch});

/// What the user chose for a backup vault that already exists locally.
enum MergeChoice { merge, keepBoth, skip }

/// Prompts supplied by the UI layer while vaults are merged or restored.
abstract interface class MergePrompts {
  /// Returns one choice per collision in order, or null to cancel.
  Future<List<MergeChoice>?> chooseActions(
    List<({VaultRecord source, VaultRecord target})> collisions,
  );

  /// Asks for [vault]'s passphrase until [verify] accepts one. Returns false
  /// when the prompt is dismissed. [destination] tells whether accounts are
  /// being added to the vault or read from it.
  Future<bool> requestPassphrase(
    VaultRecord vault, {
    required bool destination,
    required Future<bool> Function(String passphrase) verify,
  });
}

/// Grants access to a vault's contents.
abstract interface class VaultAuthorizer {
  /// Returns the open session when [id] is unlocked. Otherwise opens the vault
  /// with [credential] without changing the visible vault. Returns null when
  /// access cannot be granted.
  Future<VaultAccess?> authorize(String id, {String? credential});
}

/// Uses the open session for [vault], or asks for its passphrase. Returns null
/// when the prompt is dismissed.
Future<VaultAccess?> requestVaultAccess(
  VaultAuthorizer vaults,
  MergePrompts prompts,
  VaultRecord vault, {
  bool destination = true,
}) async {
  var access = await vaults.authorize(vault.id);
  if (access != null) return access;
  await prompts.requestPassphrase(
    vault,
    destination: destination,
    verify: (passphrase) async {
      access = await vaults.authorize(vault.id, credential: passphrase);
      return access != null;
    },
  );
  return access;
}
