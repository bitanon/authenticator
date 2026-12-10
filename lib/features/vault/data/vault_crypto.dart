import 'dart:convert';
import 'dart:typed_data';

import 'package:cipherlib/cipherlib.dart' show AES;
import 'package:hashlib/random.dart' show randomBytes;

import '../../../shared/errors.dart';
import '../domain/vault.dart';
import 'vault_kdf_native.dart'
    if (dart.library.js_interop) 'vault_kdf_web.dart';

/// A decrypted envelope together with the key material that opened it.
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
      deriveKeyInBackground(utf8.encode(credential), salt);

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
  static String envelopeId(String blob) => _read(blob, null).id;

  /// Opens [blob] with an already derived [key]. Throws
  /// [AppError.wrongCredential] when the key doesn't open it.
  static DecryptedVault open(String blob, Uint8List key, {String? expectedId}) {
    if (key.length != keyLength) throw ArgumentError('Invalid key length');
    final envelope = _read(blob, expectedId);
    final nonce = Uint8List.sublistView(envelope.body, 0, _nonceLength);
    final ciphertext = Uint8List.sublistView(envelope.body, _nonceLength);
    final Uint8List plaintext;
    try {
      plaintext = AES(
        key,
      ).gcm(nonce, aad: utf8.encode(envelope.header)).decrypt(ciphertext);
    } on StateError {
      throw AppError.wrongCredential;
    }
    return (
      id: envelope.id,
      json: utf8.decode(plaintext),
      key: key,
      salt: envelope.salt,
    );
  }

  /// Opens [blob] with the passphrase or password it was sealed under.
  static Future<DecryptedVault> openWithCredential(
    String blob,
    String credential, {
    String? expectedId,
  }) async {
    final envelope = _read(blob, expectedId);
    final key = await deriveKey(credential, envelope.salt);
    try {
      return open(blob, key);
    } catch (_) {
      key.fillRange(0, key.length, 0);
      rethrow;
    }
  }

  static _Envelope _read(String blob, String? expectedId) {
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
    final Uint8List body;
    try {
      salt = base64Url.decode(blob.substring(idEnd + 1, saltEnd));
      body = base64Url.decode(blob.substring(saltEnd + 1));
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    if (salt.length != saltLength || body.length < _nonceLength + _tagLength) {
      throw AppError.unsupportedFile;
    }
    return (
      id: id,
      header: blob.substring(0, saltEnd + 1),
      salt: salt,
      body: body,
    );
  }
}
