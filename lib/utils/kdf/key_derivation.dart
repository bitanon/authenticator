import 'dart:typed_data';

import 'package:hashlib/hashlib.dart'
    show Argon2Security, argon2id, pbkdf2, scrypt;

/// The slow key derivations the app runs: Argon2id for vaults and backups,
/// and scrypt and PBKDF2-HMAC-SHA256 for encrypted Aegis and 2FAS exports.
enum KdfKind { argon2id, scrypt, pbkdf2Sha256 }

/// One key derivation and its cost. [cost] is the memory in KiB, the passes
/// and the lanes for Argon2id; N, r and p for scrypt; and the rounds for
/// PBKDF2, with the other two left at zero.
typedef KdfRequest = ({
  KdfKind kind,
  List<int> secret,
  List<int> salt,
  (int, int, int) cost,
  int length,
});

/// Runs [request] on the calling thread. Use `deriveKeyInBackground` from
/// the UI.
Uint8List deriveKey(KdfRequest request) {
  final (a, b, c) = request.cost;
  return Uint8List.fromList(switch (request.kind) {
    KdfKind.argon2id => argon2id(
      request.secret,
      request.salt,
      hashLength: request.length,
      security: Argon2Security('Bitanon', m: a, t: b, p: c),
    ).bytes,
    KdfKind.scrypt => scrypt(
      request.secret,
      request.salt,
      N: a,
      r: b,
      p: c,
      dklen: request.length,
    ).bytes,
    KdfKind.pbkdf2Sha256 => pbkdf2(
      request.secret,
      request.salt,
      a,
      request.length,
    ).bytes,
  });
}
