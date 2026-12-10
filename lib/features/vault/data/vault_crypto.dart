import 'dart:convert';
import 'dart:typed_data';

import 'package:cipherlib/cipherlib.dart' show AES;
import 'package:hashlib/random.dart' show randomBytes;

import '../../../shared/background_kdf_native.dart'
    if (dart.library.js_interop) '../../../shared/background_kdf_web.dart';
import '../../../shared/errors.dart';
import '../domain/vault.dart';
import 'derive_vault_key.dart';

/// A decrypted envelope together with the key material that opened it.
typedef DecryptedVault = ({
  String id,
  String json,
  Uint8List key,
  Uint8List salt,
});

typedef _Header = ({String id, String text, Uint8List salt, int end});

/// Encryption at rest for vaults and backups: an Argon2id key and
/// AES-256-GCM.
///
/// Envelope: `bitanon.1.<id>.<salt>.<nonce | ciphertext | tag>`, with
/// base64url fields. Everything up to the last dot is authenticated as
/// associated data, so a payload can't be moved to another ID or salt. A
/// vault's envelope carries its vault ID, and a full backup's carries
/// [allVaultsId].
abstract final class VaultCrypto {
  static const saltLength = 16;
  static const keyLength = 32;
  static const _nonceLength = 12;
  static const _tagLength = 16;
  static const _prefix = 'bitanon.1.';

  /// Salts are 16 bytes, so their padded base64url form is always this long.
  static const _saltTextLength = 24;

  /// The longest vault envelope, and the longest full backup.
  static const maxVaultLength = 8 * 1024 * 1024;
  static const maxBundleLength = 64 * 1024 * 1024;

  static int _maxLength(String id) =>
      id == allVaultsId ? maxBundleLength : maxVaultLength;

  static Uint8List newSalt() => randomBytes(saltLength);

  /// Derives a key off the UI thread.
  static Future<Uint8List> deriveKey(String credential, Uint8List salt) =>
      deriveKeyInBackground(vaultKeyRequest(credential, salt));

  /// Seals [plaintext] for envelope [id]. Throws [AppError.tooLarge] past the
  /// limit for that kind of envelope.
  static String seal(
    String plaintext,
    Uint8List key,
    Uint8List salt,
    String id,
  ) {
    if (!isValidEnvelopeId(id) ||
        key.length != keyLength ||
        salt.length != saltLength) {
      throw ArgumentError('Invalid envelope parameters');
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
    if (result.length > _maxLength(id)) throw AppError.tooLarge;
    return result;
  }

  /// The ID named by [blob]'s header. It is only trustworthy once the
  /// envelope has been opened.
  static String envelopeId(String blob) => _header(blob, null).id;

  /// Opens [blob] with an already derived [key]. Throws
  /// [AppError.wrongCredential] when the key doesn't open it.
  static DecryptedVault open(String blob, Uint8List key, {String? expectedId}) {
    if (key.length != keyLength) throw ArgumentError('Invalid key length');
    final header = _header(blob, expectedId);
    final Uint8List body;
    try {
      body = base64Url.decode(blob.substring(header.end));
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    if (body.length < _nonceLength + _tagLength) {
      throw AppError.unsupportedFile;
    }
    final nonce = Uint8List.sublistView(body, 0, _nonceLength);
    final ciphertext = Uint8List.sublistView(body, _nonceLength);
    final Uint8List plaintext;
    try {
      plaintext = AES(
        key,
      ).gcm(nonce, aad: utf8.encode(header.text)).decrypt(ciphertext);
    } on StateError {
      throw AppError.wrongCredential;
    }
    final String json;
    try {
      json = utf8.decode(plaintext);
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    return (id: header.id, json: json, key: key, salt: header.salt);
  }

  /// Opens [blob] with the passphrase or password it was sealed under.
  static Future<DecryptedVault> openWithCredential(
    String blob,
    String credential, {
    String? expectedId,
  }) async {
    final header = _header(blob, expectedId);
    final key = await deriveKey(credential, header.salt);
    try {
      return open(blob, key);
    } catch (_) {
      key.fillRange(0, key.length, 0);
      rethrow;
    }
  }

  /// Reads the header alone, which is cheap even for a large backup: its
  /// ID, its text (the associated data), its salt and where the body starts.
  static _Header _header(String blob, String? expectedId) {
    if (blob.length > maxBundleLength) throw AppError.tooLarge;
    if (!blob.startsWith(_prefix)) throw AppError.unsupportedFile;
    final start = _prefix.length;
    final idEnd = blob.indexOf('.', start);
    final saltEnd = idEnd + 1 + _saltTextLength;
    if (idEnd <= start ||
        idEnd - start > 64 ||
        saltEnd >= blob.length ||
        blob[saltEnd] != '.') {
      throw AppError.unsupportedFile;
    }
    final id = blob.substring(start, idEnd);
    if (!isValidEnvelopeId(id) || (expectedId != null && id != expectedId)) {
      throw AppError.unsupportedFile;
    }
    if (blob.length > _maxLength(id)) throw AppError.tooLarge;
    final Uint8List salt;
    try {
      salt = base64Url.decode(blob.substring(idEnd + 1, saltEnd));
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    // A body shorter than a nonce and a tag in base64 can't be an envelope.
    const minBody = (_nonceLength + _tagLength + 2) ~/ 3 * 4;
    if (salt.length != saltLength || blob.length - saltEnd - 1 < minBody) {
      throw AppError.unsupportedFile;
    }
    return (
      id: id,
      text: blob.substring(0, saltEnd + 1),
      salt: salt,
      end: saltEnd + 1,
    );
  }
}
