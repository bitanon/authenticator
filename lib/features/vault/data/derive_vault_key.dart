import 'dart:convert';

import 'package:unorm_dart/unorm_dart.dart' as unorm;

import '../../../shared/key_derivation.dart';

/// The key derivation for a vault or backup sealed under [credential]:
/// Argon2id with 64 MiB, 3 passes and 1 lane, giving a 32-byte key.
///
/// The credential is put in Unicode Normalization Form C first, so a
/// passphrase opens its vault however the keyboard spelled its accents.
KdfRequest vaultKeyRequest(String credential, List<int> salt) => (
  kind: KdfKind.argon2id,
  secret: utf8.encode(unorm.nfc(credential)),
  salt: salt,
  cost: (65536, 3, 1),
  length: 32,
);
