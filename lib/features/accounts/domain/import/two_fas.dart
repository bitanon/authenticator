import 'dart:convert';
import 'dart:typed_data';

import 'package:cipherlib/cipherlib.dart' show AES;

import '../../../../shared/background_kdf_native.dart'
    if (dart.library.js_interop) '../../../../shared/background_kdf_web.dart';
import '../../../../shared/errors.dart';
import '../../../../shared/key_derivation.dart';
import '../../../../vault/model/account.dart';
import '../otpauth.dart';

/// Reads a 2FAS backup, plain or encrypted. Services it can't use come back
/// as null.
///
/// An encrypted backup keeps its services in `servicesEncrypted` as
/// `ciphertext:salt:iv` in base64, sealed with AES-256-GCM under a key from
/// PBKDF2-HMAC-SHA256 with 10,000 rounds.
Future<List<Account?>> readTwoFas(
  Map<String, Object?> json,
  String? password,
) async {
  final sealed = json['servicesEncrypted'];
  final services = sealed is String
      ? await _open(sealed, password)
      : json['services'];
  if (services is! List<Object?>) throw AppError.unsupportedFile;
  return [for (final service in services) _service(service)];
}

Future<Object?> _open(String sealed, String? password) async {
  if (password == null) throw AppError.needsPassword;
  final parts = sealed.split(':');
  if (parts.length < 3) throw AppError.unsupportedFile;
  final data = base64.decode(parts[0]);
  final salt = base64.decode(parts[1]);
  final iv = base64.decode(parts[2]);
  final key = await deriveKeyInBackground((
    kind: KdfKind.pbkdf2Sha256,
    secret: utf8.encode(password),
    salt: salt,
    cost: (10000, 0, 0),
    length: 32,
  ));
  final Uint8List plain;
  try {
    plain = AES(key).gcm(iv).decrypt(data);
  } on StateError {
    throw AppError.wrongCredential;
  }
  return jsonDecode(utf8.decode(plain));
}

Account? _service(Object? service) {
  if (service is! Map<String, Object?>) return null;
  final otp = service['otp'];
  if (otp is! Map<String, Object?>) return null;
  final name = service['name'];
  return OtpAuth.fromFields(
    kind: otp['tokenType'] ?? 'totp',
    issuer: name is String && name.trim().isNotEmpty ? name : otp['issuer'],
    label: otp['account'] ?? otp['label'],
    secret: service['secret'],
    algorithm: otp['algorithm'],
    digits: otp['digits'],
    period: otp['period'],
    counter: otp['counter'],
  );
}
