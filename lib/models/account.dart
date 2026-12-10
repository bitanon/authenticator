import 'package:material_ui/material_ui.dart';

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

final _accountId = RegExp(r'^[0-9a-f]{64}$');

bool isAccountId(String id) => _accountId.hasMatch(id);
