import 'dart:convert';

import 'package:hashlib/hashlib.dart' show sha256;
import 'package:material_ui/material_ui.dart';

import '../../shared/util.dart';
import 'otp_rules.dart';

/// How an account makes its codes.
enum OtpKind {
  /// A new code every period (RFC 6238).
  totp,

  /// A new code each time the counter moves on (RFC 4226).
  hotp,

  /// Steam Guard: five characters, a new code every 30 seconds.
  steam,
}

/// One account in a vault.
@immutable
class Account {
  const Account({
    required this.id,
    required this.issuer,
    required this.label,
    required this.secret,
    required this.color,
    this.kind = OtpKind.totp,
    this.algorithm = 'SHA-1',
    this.digits = 6,
    this.period = OtpRules.defaultPeriod,
    this.counter = 0,
    this.pinned = false,
    this.updatedAt = 0,
  });

  final String id;
  final String issuer;
  final String label;

  /// The base32 secret, upper case, without spaces or padding.
  final String secret;
  final Color color;
  final OtpKind kind;
  final String algorithm;
  final int digits;

  /// Seconds each code lasts. HOTP accounts keep the default and ignore it.
  final int period;

  /// The counter of the current HOTP code. Zero for the other kinds.
  final int counter;

  /// Pinned accounts are listed first.
  final bool pinned;

  /// When this account was last created or edited, in epoch milliseconds.
  /// A merge keeps the newer copy.
  final int updatedAt;

  /// What the account is called: its issuer, or its label without one.
  String get name => issuer.isEmpty ? label : issuer;

  /// Whether the code engine supports these settings and the stored values
  /// are in range.
  bool get isUsable =>
      isAccountId(id) &&
      OtpRules.isValidSecret(secret) &&
      updatedAt >= 0 &&
      updatedAt <= OtpRules.maxCounter &&
      switch (kind) {
        OtpKind.steam =>
          digits == OtpRules.steamDigits &&
              algorithm == 'SHA-1' &&
              period == OtpRules.defaultPeriod &&
              counter == 0,
        OtpKind.totp =>
          OtpRules.algorithms.contains(algorithm) &&
              OtpRules.digitOptions.contains(digits) &&
              period >= 1 &&
              period <= OtpRules.maxPeriod &&
              counter == 0,
        OtpKind.hotp =>
          OtpRules.algorithms.contains(algorithm) &&
              OtpRules.digitOptions.contains(digits) &&
              period == OtpRules.defaultPeriod &&
              counter >= 0 &&
              counter <= OtpRules.maxCounter,
      };

  Account copyWith({
    String? issuer,
    String? label,
    int? counter,
    bool? pinned,
    int? updatedAt,
  }) => Account(
    id: id,
    issuer: issuer ?? this.issuer,
    label: label ?? this.label,
    secret: secret,
    color: color,
    kind: kind,
    algorithm: algorithm,
    digits: digits,
    period: period,
    counter: counter ?? this.counter,
    pinned: pinned ?? this.pinned,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'issuer': issuer,
    'label': label,
    'secret': secret,
    'color': color.toARGB32(),
    'kind': kind.name,
    'algorithm': algorithm,
    'digits': digits,
    'period': period,
    'counter': counter,
    'pinned': pinned,
    'updatedAt': updatedAt,
  };

  /// Reads a stored account. Returns null unless every field is present with
  /// the expected type. Use [isUsable] to check the values.
  static Account? tryFromJson(Object? json) => switch (json) {
    {
      'id': final String id,
      'issuer': final String issuer,
      'label': final String label,
      'secret': final String secret,
      'color': final int color,
      'kind': final String kind,
      'algorithm': final String algorithm,
      'digits': final int digits,
      'period': final int period,
      'counter': final int counter,
      'pinned': final bool pinned,
      'updatedAt': final int updatedAt,
    }
        when _kinds.containsKey(kind) =>
      Account(
        id: id,
        issuer: issuer,
        label: label,
        secret: secret,
        color: Color(color),
        kind: _kinds[kind]!,
        algorithm: algorithm,
        digits: digits,
        period: period,
        counter: counter,
        pinned: pinned,
        updatedAt: updatedAt,
      ),
    _ => null,
  };

  static final _kinds = OtpKind.values.asNameMap();
}

/// Account IDs are the SHA-256 of the setup QR content, so scanning the same
/// code twice gives the same account.
String accountIdFromQr(String content) => sha256.string(content, utf8).hex();

final _accountId = RegExp(r'^[0-9a-f]{64}$');

bool isAccountId(String id) => _accountId.hasMatch(id);

/// The accounts that match [query], best matches first: word prefixes, then
/// other substrings, then near matches (see [matchRank]). Within each group
/// pinned accounts come first, then the rest A to Z.
List<Account> filterAccounts(List<Account> accounts, String query) {
  final ranked = [
    for (final account in accounts)
      if (matchRank(query, '${account.issuer} ${account.label}')
          case final rank?)
        (account: account, rank: rank),
  ];
  ranked.sort((a, b) {
    if (a.rank != b.rank) return a.rank.compareTo(b.rank);
    if (a.account.pinned != b.account.pinned) return a.account.pinned ? -1 : 1;
    final issuer = a.account.issuer.toLowerCase().compareTo(
      b.account.issuer.toLowerCase(),
    );
    if (issuer != 0) return issuer;
    return a.account.label.toLowerCase().compareTo(
      b.account.label.toLowerCase(),
    );
  });
  return [for (final item in ranked) item.account];
}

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
