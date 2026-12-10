import 'dart:typed_data';

import 'package:hashlib/hashlib.dart'
    show BlockHashBase, HMAC, sha1, sha256, sha512;

import 'account.dart';
import 'code_time.dart';

/// Makes the codes for all three kinds of account. Each code is an HMAC of
/// an 8-byte counter, cut down by dynamic truncation (RFC 4226). Time-based
/// kinds count periods since the epoch (RFC 6238).
abstract final class Otp {
  /// Supported HMAC algorithms, in their stored spelling.
  static const algorithms = ['SHA-1', 'SHA-256', 'SHA-512'];

  /// Supported code lengths for TOTP and HOTP.
  static const digitOptions = [6, 7, 8];

  /// Steam Guard codes are always this long, from [_steamAlphabet].
  static const steamDigits = 5;

  static const defaultPeriod = 30;
  static const maxPeriod = 86400;

  /// The largest whole number every platform holds exactly.
  static const maxCounter = 9007199254740991;

  static const _steamAlphabet = '23456789BCDFGHJKMNPQRTVWXY';
  static const _powers = [
    1,
    10,
    100,
    1000,
    10000,
    100000,
    1000000,
    10000000,
    100000000,
  ];

  // Weak keys let the cache go with its account when the vault closes.
  static final _caches = Expando<_CodeCache>();

  /// [secret] without spaces or padding, in upper case.
  static String normalizeSecret(String secret) =>
      secret.replaceAll(RegExp(r'[\s=]'), '').toUpperCase();

  static const _base32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  /// The bytes of a base32 secret, or null when it isn't valid base32.
  ///
  /// Bits left over after the last whole byte are ignored, as other
  /// authenticator apps do, so a key typed without its canonical last
  /// character still works. A length that leaves 1, 3 or 6 characters in
  /// the last group of 8 can't come from any byte string and is refused.
  static Uint8List? decodeSecret(String secret) {
    final text = normalizeSecret(secret);
    if (text.isEmpty || const {1, 3, 6}.contains(text.length % 8)) return null;
    final bytes = Uint8List(text.length * 5 ~/ 8);
    var buffer = 0;
    var bits = 0;
    var index = 0;
    for (final unit in text.codeUnits) {
      final value = _base32.indexOf(String.fromCharCode(unit));
      if (value < 0) return null;
      // At most 12 bits are held, so the shifts stay exact on the web.
      buffer = buffer << 5 | value;
      bits += 5;
      if (bits >= 8) {
        bits -= 8;
        bytes[index++] = buffer >> bits;
        buffer &= (1 << bits) - 1;
      }
    }
    return bytes;
  }

  static bool isValidSecret(String secret) => decodeSecret(secret) != null;

  /// The code for [counter], which is the time step for time-based kinds.
  static String code({
    required OtpKind kind,
    required List<int> key,
    required String algorithm,
    required int digits,
    required int counter,
  }) {
    final mac = HMAC(_hash(algorithm)).by(key).convert(_bytes(counter)).bytes;
    final offset = mac.last & 0x0F;
    var value =
        (mac[offset] & 0x7F) << 24 |
        mac[offset + 1] << 16 |
        mac[offset + 2] << 8 |
        mac[offset + 3];
    if (kind != OtpKind.steam) {
      return (value % _powers[digits]).toString().padLeft(digits, '0');
    }
    final out = StringBuffer();
    for (var i = 0; i < steamDigits; i++) {
      out.write(_steamAlphabet[value % _steamAlphabet.length]);
      value ~/= _steamAlphabet.length;
    }
    return out.toString();
  }

  /// The time step of a [period] at [at], or now by [CodeTime].
  static int step(int period, {DateTime? at}) =>
      (at ?? CodeTime.now()).millisecondsSinceEpoch ~/ 1000 ~/ period;

  /// Whole seconds left in the current period.
  static int remaining(int period) =>
      period - CodeTime.now().millisecondsSinceEpoch ~/ 1000 % period;

  /// The part of the current period still left, from 1 down to 0.
  static double progress(int period) {
    final seconds = CodeTime.now().millisecondsSinceEpoch / 1000;
    return 1 - seconds % period / period;
  }

  /// The account's code now: for HOTP, the code of its counter.
  static String current(Account account) => _at(account, 0);

  /// The code after the current one.
  static String next(Account account) => _at(account, 1);

  static String _at(Account account, int ahead) {
    final counter =
        (account.kind == OtpKind.hotp
            ? account.counter
            : step(account.period)) +
        ahead;
    final cache = _caches[account] ??= _CodeCache();
    return cache.read(counter, () {
      final key = decodeSecret(account.secret);
      if (key == null) return '-' * account.digits;
      return code(
        kind: account.kind,
        key: key,
        algorithm: account.algorithm,
        digits: account.digits,
        counter: counter,
      );
    });
  }

  /// Groups digits for reading: `123 456`, `123 4567` or `1234 5678`.
  static String format(String code) => switch (code.length) {
    6 || 7 => '${code.substring(0, 3)} ${code.substring(3)}',
    8 => '${code.substring(0, 4)} ${code.substring(4)}',
    _ => code,
  };

  static BlockHashBase _hash(String algorithm) => switch (algorithm) {
    'SHA-256' => sha256,
    'SHA-512' => sha512,
    _ => sha1,
  };

  /// [counter] as 8 big-endian bytes. Division keeps it exact on the web,
  /// where bit operators only see 32 bits.
  static Uint8List _bytes(int counter) {
    final bytes = Uint8List(8);
    var rest = counter;
    for (var i = 7; i >= 0 && rest > 0; i--) {
      bytes[i] = rest % 256;
      rest ~/= 256;
    }
    return bytes;
  }
}

/// Keeps the two codes made last for one account.
final class _CodeCache {
  final _codes = <int, String>{};

  String read(int counter, String Function() make) {
    final cached = _codes[counter];
    if (cached != null) return cached;
    if (_codes.length >= 2) _codes.remove(_codes.keys.first);
    return _codes[counter] = make();
  }
}
