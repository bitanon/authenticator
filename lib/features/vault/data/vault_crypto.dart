import 'dart:convert';
import 'dart:typed_data';

import 'package:cipherlib/cipherlib.dart' show AES;
import 'package:hashlib/random.dart' show randomBytes;

import '../../accounts/domain/account.dart';
import '../../accounts/domain/totp.dart';
import '../domain/vault.dart';
import 'vault_kdf_native.dart'
    if (dart.library.js_interop) 'vault_kdf_web.dart';

/// A decrypted vault payload together with the key material that opened it.
typedef DecryptedVault = ({
  String id,
  String json,
  Uint8List key,
  Uint8List salt,
});

typedef _Envelope = ({
  String id,
  String header,
  Uint8List salt,
  Uint8List body,
});

/// Encryption at rest for vaults and their `.anon` backups: Argon2id key
/// derivation and AES-256-GCM.
///
/// Envelope: `bitanon.2.<vault id>.<salt>.<nonce | ciphertext | tag>`, with
/// base64url fields. Everything up to the last dot is authenticated as
/// associated data, so a payload cannot be moved to another vault ID or salt.
abstract final class VaultCrypto {
  static const saltLength = 16;
  static const keyLength = 32;
  static const _nonceLength = 12;
  static const _tagLength = 16;
  static const _prefix = 'bitanon.2.';

  /// Salts are 16 bytes, so their padded base64url form is always this long.
  static const _saltTextLength = 24;
  static const maxEnvelopeLength = 8 * 1024 * 1024;

  static Uint8List newSalt() => randomBytes(saltLength);

  /// Derives the vault key off the UI thread.
  static Future<Uint8List> deriveKey(String credential, Uint8List salt) =>
      deriveKeyInBackground(utf8.encode(credential), salt);

  static String seal(
    String plaintext,
    Uint8List key,
    Uint8List salt,
    String id,
  ) {
    if (!isValidVaultId(id)) throw const FormatException('Invalid vault ID');
    if (key.length != keyLength || salt.length != saltLength) {
      throw ArgumentError('Invalid vault key material');
    }
    final header = '$_prefix$id.${base64Url.encode(salt)}.';
    final nonce = randomBytes(_nonceLength);
    final ciphertext = AES(
      key,
    ).gcm(nonce, aad: utf8.encode(header)).encrypt(utf8.encode(plaintext));
    final body = BytesBuilder(copy: false)
      ..add(nonce)
      ..add(ciphertext);
    final result = '$header${base64Url.encode(body.takeBytes())}';
    if (result.length > maxEnvelopeLength) {
      throw const FormatException('Vault is too large');
    }
    return result;
  }

  /// The vault ID named by [blob]'s header. It is only trustworthy once the
  /// envelope has been opened.
  static String envelopeId(String blob) => _read(blob, null).id;

  /// Opens [blob] with an already derived [key].
  static DecryptedVault open(String blob, Uint8List key, {String? expectedId}) {
    if (key.length != keyLength) {
      throw ArgumentError('Invalid vault key material');
    }
    final envelope = _read(blob, expectedId);
    final nonce = Uint8List.sublistView(envelope.body, 0, _nonceLength);
    final ciphertext = Uint8List.sublistView(envelope.body, _nonceLength);
    final plaintext = AES(
      key,
    ).gcm(nonce, aad: utf8.encode(envelope.header)).decrypt(ciphertext);
    return (
      id: envelope.id,
      json: utf8.decode(plaintext),
      key: key,
      salt: envelope.salt,
    );
  }

  /// Opens [blob] with the passphrase it was sealed under. Throws when the
  /// passphrase is wrong or the envelope is malformed.
  static Future<DecryptedVault> openWithCredential(
    String blob,
    String credential, {
    String? expectedId,
  }) async {
    final envelope = _read(blob, expectedId);
    return open(blob, await deriveKey(credential, envelope.salt));
  }

  static _Envelope _read(String blob, String? expectedId) {
    if (!blob.startsWith(_prefix) || blob.length > maxEnvelopeLength) {
      throw const FormatException('Unsupported vault envelope');
    }
    final start = _prefix.length;
    final idEnd = blob.indexOf('.', start);
    final saltEnd = idEnd + 1 + _saltTextLength;
    if (idEnd <= start ||
        idEnd - start > 64 ||
        saltEnd >= blob.length ||
        blob[saltEnd] != '.') {
      throw const FormatException('Invalid vault envelope');
    }
    final id = blob.substring(start, idEnd);
    final salt = base64Url.decode(blob.substring(idEnd + 1, saltEnd));
    final body = base64Url.decode(blob.substring(saltEnd + 1));
    if (!isValidVaultId(id) ||
        salt.length != saltLength ||
        body.length < _nonceLength + _tagLength) {
      throw const FormatException('Invalid vault envelope');
    }
    if (expectedId != null && id != expectedId) {
      throw const FormatException('Vault identity mismatch');
    }
    return (
      id: id,
      header: blob.substring(0, saltEnd + 1),
      salt: salt,
      body: body,
    );
  }
}

typedef VaultPayload = ({List<Account> accounts, Set<String> deleted});

/// The JSON document inside a vault envelope: its accounts and the credential
/// fingerprints of accounts deleted from it.
abstract final class VaultCodec {
  static const _version = 2;

  static String encode(List<Account> accounts, Set<String> deleted) =>
      jsonEncode({
        'version': _version,
        'accounts': [for (final account in accounts) account.toJson()],
        'deleted': deleted.toList(),
      });

  /// Rejects the whole document if any record is malformed, so a damaged or
  /// forged payload never opens partially.
  static VaultPayload decode(String json) {
    final map = jsonDecode(json);
    if (map is! Map<String, dynamic> || map['version'] != _version) {
      throw const FormatException('Unsupported vault data');
    }
    final accountList = map['accounts'];
    final deletedList = map['deleted'];
    if (accountList is! List || deletedList is! List) {
      throw const FormatException('Unsupported vault data');
    }
    final deleted = <String>{};
    for (final value in deletedList) {
      if (value is! String || !isAccountId(value) || !deleted.add(value)) {
        throw const FormatException('Invalid deletion history');
      }
    }
    final accounts = <Account>[];
    final ids = <String>{};
    for (final value in accountList) {
      final account = Account.tryFromJson(value);
      if (account == null ||
          !isAccountId(account.id) ||
          !ids.add(account.id) ||
          account.period < 1 ||
          account.updatedAt < 0 ||
          account.updatedAt >= 9007199254740990 ||
          !Totp.digitOptions.contains(account.digits) ||
          !Totp.algorithms.contains(account.algorithm) ||
          !Totp.isValidSecret(account.secret)) {
        throw const FormatException('Invalid account record');
      }
      accounts.add(account);
    }
    return (accounts: accounts, deleted: deleted);
  }
}
