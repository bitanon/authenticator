import 'dart:typed_data';

/// What a stored account may hold: the algorithms, code lengths,
/// periods and counters it allows, and how its secret is read. Codes are
/// made from these by `Otp` in the accounts feature.
abstract final class OtpRules {
  /// Supported HMAC algorithms, in their stored spelling.
  static const algorithms = ['SHA-1', 'SHA-256', 'SHA-512'];

  /// Supported code lengths for TOTP and HOTP.
  static const digitOptions = [6, 7, 8];

  /// Steam Guard codes are always this long.
  static const steamDigits = 5;

  static const defaultPeriod = 30;
  static const maxPeriod = 86400;

  /// The largest whole number every platform holds exactly.
  static const maxCounter = 9007199254740991;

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
}
