import 'dart:convert';
import 'dart:typed_data';

import 'package:cipherlib/cipherlib.dart' show AES;
import 'package:flutter/foundation.dart' show compute;
import 'package:hashlib/codecs.dart' show tryFromHex;
import 'package:hashlib/hashlib.dart' show scrypt;

import '../../../../shared/errors.dart';
import '../account.dart';
import '../otpauth.dart';

/// Reads an Aegis export, plain or encrypted. Entries Aegis can hold but
/// Bitanon can't, such as mOTP, come back as null.
///
/// An encrypted export seals `db` with AES-256-GCM under a master key. Each
/// password slot holds that key, sealed under a key derived from the
/// password with scrypt and the slot's own salt, N, r and p.
Future<List<Account?>> readAegis(
  Map<String, Object?> json,
  String? password,
) async {
  final db = json['db'];
  if (db is! String) return _entries(db);
  if (password == null) throw AppError.needsPassword;
  final header = json['header'];
  if (header case {
    'slots': final List<Object?> slots,
    'params': {'nonce': final String nonce, 'tag': final String tag},
  }) {
    final master = await _masterKey(slots, password);
    final plain =
        _open(master, _hex(nonce), base64.decode(db), _hex(tag)) ??
        (throw AppError.unsupportedFile);
    return _entries(jsonDecode(utf8.decode(plain)));
  }
  throw AppError.unsupportedFile;
}

Future<Uint8List> _masterKey(List<Object?> slots, String password) async {
  for (final slot in slots) {
    if (slot case {
      'type': 1,
      'key': final String key,
      'key_params': {'nonce': final String nonce, 'tag': final String tag},
      'n': final int n,
      'r': final int r,
      'p': final int p,
      'salt': final String salt,
    }) {
      if (!_affordable(n, r, p)) throw AppError.unsupportedFile;
      final derived = await compute(_scrypt, (
        utf8.encode(password),
        _hex(salt),
        n,
        r,
        p,
      ));
      final master = _open(derived, _hex(nonce), _hex(key), _hex(tag));
      if (master != null) return master;
    }
  }
  throw AppError.wrongCredential;
}

/// Aegis uses N = 2^15, r = 8 and p = 1. Much larger values would take too
/// much memory or time, so a file asking for them is refused.
bool _affordable(int n, int r, int p) =>
    n > 1 &&
    n & (n - 1) == 0 &&
    r >= 1 &&
    p >= 1 &&
    p <= 4 &&
    128 * r * n <= 128 * 1024 * 1024;

Uint8List _scrypt((List<int>, List<int>, int, int, int) input) => scrypt(
  input.$1,
  input.$2,
  N: input.$3,
  r: input.$4,
  p: input.$5,
  dklen: 32,
).bytes;

/// Opens AES-GCM [data] whose tag is stored apart from it, or returns null
/// when the key is wrong.
Uint8List? _open(
  List<int> key,
  List<int> nonce,
  List<int> data,
  List<int> tag,
) {
  try {
    return AES(key).gcm(nonce).decrypt([...data, ...tag]);
  } on StateError {
    return null;
  }
}

Uint8List _hex(String value) =>
    tryFromHex(value) ?? (throw AppError.unsupportedFile);

List<Account?> _entries(Object? db) {
  if (db case {'entries': final List<Object?> entries}) {
    return [for (final entry in entries) _entry(entry)];
  }
  throw AppError.unsupportedFile;
}

Account? _entry(Object? entry) {
  if (entry is! Map<String, Object?>) return null;
  final info = entry['info'];
  if (info is! Map<String, Object?>) return null;
  return OtpAuth.fromFields(
    kind: entry['type'],
    issuer: entry['issuer'],
    label: entry['name'],
    secret: info['secret'],
    algorithm: info['algo'],
    digits: info['digits'],
    period: info['period'],
    counter: info['counter'],
    pinned: entry['favorite'] == true,
  );
}
