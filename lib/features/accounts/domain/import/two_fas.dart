import 'dart:convert';
import 'dart:typed_data';

import 'package:cipherlib/cipherlib.dart' show AES;
import 'package:flutter/foundation.dart' show compute;
import 'package:hashlib/hashlib.dart' show pbkdf2;

import '../../../../shared/errors.dart';
import '../account.dart';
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
  final key = await compute(_pbkdf2, (utf8.encode(password), salt));
  final Uint8List plain;
  try {
    plain = AES(key).gcm(iv).decrypt(data);
  } on StateError {
    throw AppError.wrongCredential;
  }
  return jsonDecode(utf8.decode(plain));
}

Uint8List _pbkdf2((List<int>, List<int>) input) =>
    pbkdf2(input.$1, input.$2, 10000, 32).bytes;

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
