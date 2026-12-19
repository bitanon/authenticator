import 'dart:typed_data';

import 'package:cipherlib/cipherlib.dart' show AES;
import 'package:hashlib/codecs.dart';
import 'package:hashlib/random.dart' show randomBytes;

import '../../models/app_error.dart';
import '../../utils/kdf/background_kdf_native.dart'
    if (dart.library.js_interop) '../../utils/kdf/background_kdf_web.dart';
import 'derive_vault_key.dart';

/// A decrypted envelope together with the key material that opened it.
typedef OpenedEnvelope = ({String json, Uint8List key, Uint8List salt});

typedef _Header = ({String id, String text, Uint8List salt, int end});

/// Encryption at rest for the app's vaults and for backups: an Argon2id
/// key and AES-256-GCM.
///
/// Envelope: `bitanon.1.<id>.<salt>.<nonce | ciphertext | tag>`, with
/// base64url fields. Everything up to the last dot is authenticated as
/// associated data, so a payload can't be moved to another kind or salt.
/// The app's vaults use the ID [dataId] and a backup file [backupId]. An
/// envelope from a later version, `bitanon.<n>.` with n above 1, is refused
/// with [AppError.newerVersion].
abstract final class VaultCrypto {
  static const saltLength = 16;
  static const keyLength = 32;
  static const _nonceLength = 12;
  static const _tagLength = 16;
  static const _prefix = 'bitanon.1.';

  /// The start of an envelope of any version. Past [_prefix], a later one.
  static final _anyVersion = RegExp(r'bitanon\.[1-9][0-9]*\.');

  /// The envelope ID of the vaults stored on this device.
  static const dataId = 'vaults';

  /// The envelope ID of a backup file.
  static const backupId = 'backup';

  /// Salts are 16 bytes, so their padded base64url form is always this long.
  static const _saltTextLength = 24;

  /// The longest envelope of either kind.
  static const maxLength = 64 * 1024 * 1024;

  static Uint8List newSalt() => randomBytes(saltLength);

  static Uint8List newNonce() => randomBytes(_nonceLength);

  /// Derives a key off the UI thread.
  static Future<Uint8List> deriveKey(String credential, Uint8List salt) =>
      deriveKeyInBackground(vaultKeyRequest(credential, salt));

  /// Seals [plaintext] as an envelope of kind [id]. Throws
  /// [AppError.tooLarge] past [maxLength].
  static String seal(
    String plaintext,
    Uint8List key,
    Uint8List salt,
    String id,
  ) {
    if (!_isKnownId(id) ||
        key.length != keyLength ||
        salt.length != saltLength) {
      throw ArgumentError('Invalid envelope parameters');
    }
    final header = '$_prefix$id.${toBase64(salt, url: true)}.';
    final nonce = newNonce();
    final ciphertext = AES(key)
        .gcm(nonce, aad: toUtf8(header))
        .encrypt(toUtf8(plaintext));
    final body = BytesBuilder(copy: false)
      ..add(nonce)
      ..add(ciphertext);
    final result = '$header${toBase64(body.takeBytes(), url: true)}';
    if (result.length > maxLength) {
      throw AppError.tooLarge;
    }
    return result;
  }

  /// The ID named by [blob]'s header. It is only trustworthy once the
  /// envelope has been opened.
  static String envelopeId(String blob) => _header(blob, null).id;

  /// The salt named by [blob]'s header, read without opening it. Throws
  /// [AppError.unsupportedFile] when the header isn't an envelope, or names
  /// another ID than [expectedId], and [AppError.newerVersion] for a later
  /// version's envelope.
  static Uint8List saltOf(String blob, {String? expectedId}) =>
      _header(blob, expectedId).salt;

  /// Opens [blob] with an already derived [key]. Throws
  /// [AppError.wrongCredential] when the key doesn't open it.
  static OpenedEnvelope open(String blob, Uint8List key, {String? expectedId}) {
    if (key.length != keyLength) throw ArgumentError('Invalid key length');
    final header = _header(blob, expectedId);
    final Uint8List body;
    try {
      body = fromBase64(blob.substring(header.end));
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
      ).gcm(nonce, aad: toUtf8(header.text)).decrypt(ciphertext);
    } on StateError {
      throw AppError.wrongCredential;
    }
    final String json;
    try {
      json = fromUtf8(plaintext);
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    return (json: json, key: key, salt: header.salt);
  }

  /// Opens [blob] with the passphrase or password it was sealed under.
  static Future<OpenedEnvelope> openWithCredential(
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

  static bool _isKnownId(String id) => id == dataId || id == backupId;

  /// Reads the header alone, which is cheap even for a large backup: its
  /// ID, its text (the associated data), its salt and where the body starts.
  static _Header _header(String blob, String? expectedId) {
    if (blob.length > maxLength) throw AppError.tooLarge;
    if (!blob.startsWith(_prefix)) {
      throw _anyVersion.matchAsPrefix(blob) == null
          ? AppError.unsupportedFile
          : AppError.newerVersion;
    }
    final start = _prefix.length;
    final idEnd = blob.indexOf('.', start);
    final saltEnd = idEnd + 1 + _saltTextLength;
    if (idEnd <= start ||
        idEnd - start > 16 ||
        saltEnd >= blob.length ||
        blob[saltEnd] != '.') {
      throw AppError.unsupportedFile;
    }
    final id = blob.substring(start, idEnd);
    if (!_isKnownId(id) || (expectedId != null && id != expectedId)) {
      throw AppError.unsupportedFile;
    }
    final Uint8List salt;
    try {
      salt = fromBase64(blob.substring(idEnd + 1, saltEnd));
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
