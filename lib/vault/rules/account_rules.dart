import 'dart:convert';

import 'package:hashlib/hashlib.dart' show sha256;

import '../../models/otp_rules.dart';

/// Account IDs are the SHA-256 of the setup QR content, so scanning the same
/// code twice gives the same account.
String accountIdFromQr(String content) => sha256.string(content, utf8).hex();

/// The most entries one import reads, whatever the file format. The
/// message of [AppError.tooManyAccounts] names this number.
const maxImportAccounts = 1000;

/// The longest issuer or account name kept, in characters.
const maxAccountNameLength = 256;

// Control characters, and invisible marks that reorder text or hide inside
// it: zero-width space, word joiner, byte order mark and the bidirectional
// embeddings, overrides and isolates. Joiners stay, since emoji and some
// scripts need them.
final _controls = RegExp(r'[\x00-\x1F\x7F-\x9F]');
final _hidden = RegExp(r'[\u200B\u2060\uFEFF\u202A-\u202E\u2066-\u2069]');

/// [value] as an issuer or account name: control characters become spaces,
/// hidden marks go, the ends are trimmed and the length is capped at
/// [maxAccountNameLength] characters.
String cleanAccountName(String value) {
  final text = value.replaceAll(_controls, ' ').replaceAll(_hidden, '').trim();
  if (text.runes.length <= maxAccountNameLength) return text;
  return String.fromCharCodes(text.runes.take(maxAccountNameLength)).trim();
}

/// The error for a name pair, or null when one of them is filled in.
String? validateAccountName(String issuer, String label) =>
    issuer.trim().isEmpty && label.trim().isEmpty
    ? 'Enter the service or the account'
    : null;

final _base32Text = RegExp(r'^[A-Z2-7]+$');

/// The error for a setup key, or null when it decodes.
String? validateSecret(String value) {
  if (value.trim().isEmpty) return 'Enter the setup key';
  if (OtpRules.isValidSecret(value)) return null;
  if (_base32Text.hasMatch(OtpRules.normalizeSecret(value))) {
    return 'This setup key looks incomplete. Check it and try again.';
  }
  return 'Use the letters A to Z and the digits 2 to 7 from the setup key';
}

/// The error for a time step in seconds, or null when it is in range.
String? validatePeriod(String value) {
  final seconds = int.tryParse(value.trim());
  if (seconds != null && seconds >= 1 && seconds <= OtpRules.maxPeriod) {
    return null;
  }
  return 'Enter 1 to ${OtpRules.maxPeriod} seconds';
}

/// The error for a HOTP counter, or null when it is in range.
String? validateCounter(String value) {
  final counter = int.tryParse(value.trim());
  if (counter != null && counter >= 0 && counter <= OtpRules.maxCounter) {
    return null;
  }
  return 'Enter a whole number, 0 or more';
}
