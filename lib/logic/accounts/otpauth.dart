import 'package:material_ui/material_ui.dart';

import '../../models/account.dart';
import '../../models/account_colors.dart';
import '../../models/otp_rules.dart';
import '../../vault/rules/account_rules.dart';

/// Reads and writes `otpauth://` setup URIs, the format of setup QR codes,
/// and builds new accounts.
abstract final class OtpAuth {
  /// The tile color of [issuer], the same wherever it appears.
  static Color colorForIssuer(String issuer) =>
      stableColor(issuer.toLowerCase(), kBrandColors);

  /// The setup URI of [account]. Steam accounts use `otpauth://steam/`.
  static Uri setupUri(Account account) => Uri(
    scheme: 'otpauth',
    host: account.kind.name,
    pathSegments: ['${account.issuer}:${account.label}'],
    queryParameters: {
      'secret': account.secret,
      'issuer': account.issuer,
      if (account.kind != OtpKind.steam) ...{
        'algorithm': account.algorithm.replaceAll('-', ''),
        'digits': '${account.digits}',
        if (account.kind == OtpKind.hotp)
          'counter': '${account.counter}'
        else
          'period': '${account.period}',
      },
    },
  );

  /// A new account. Its ID comes from [qrContent] when it was scanned, and
  /// otherwise from its own setup URI. Names are cleaned with
  /// [cleanAccountName], a missing name falls back to the other one, and
  /// Steam settings are fixed.
  static Account createAccount({
    required OtpKind kind,
    required String issuer,
    required String label,
    required String secret,
    String algorithm = 'SHA-1',
    int digits = 6,
    int period = OtpRules.defaultPeriod,
    int counter = 0,
    bool pinned = false,
    String? qrContent,
  }) {
    final steam = kind == OtpKind.steam;
    final cleanLabel = cleanAccountName(label);
    final cleanIssuer = cleanAccountName(issuer);
    final name = cleanIssuer.isNotEmpty
        ? cleanIssuer
        : cleanLabel.isNotEmpty
        ? cleanLabel
        : 'Account';
    final draft = Account(
      id: '',
      issuer: name,
      label: cleanLabel.isEmpty ? name : cleanLabel,
      secret: OtpRules.normalizeSecret(secret),
      color: colorForIssuer(name),
      kind: kind,
      algorithm: steam ? 'SHA-1' : algorithm,
      digits: steam ? OtpRules.steamDigits : digits,
      period: kind == OtpKind.totp ? period : OtpRules.defaultPeriod,
      counter: kind == OtpKind.hotp ? counter : 0,
      pinned: pinned,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    return Account(
      id: accountIdFromQr(qrContent ?? setupUri(draft).toString()),
      issuer: draft.issuer,
      label: draft.label,
      secret: draft.secret,
      color: draft.color,
      kind: draft.kind,
      algorithm: draft.algorithm,
      digits: draft.digits,
      period: draft.period,
      counter: draft.counter,
      pinned: draft.pinned,
      updatedAt: draft.updatedAt,
    );
  }

  /// An account from loosely typed fields, such as those of an export file,
  /// or null when one is missing, has the wrong type or isn't supported.
  /// [kind] is `totp`, `hotp` or `steam` in any case. Missing settings take
  /// the usual defaults.
  static Account? fromFields({
    required Object? kind,
    required Object? issuer,
    required Object? label,
    required Object? secret,
    Object? algorithm,
    Object? digits,
    Object? period,
    Object? counter,
    bool pinned = false,
    String? qrContent,
  }) {
    final type = kind is String ? _kinds[kind.toLowerCase()] : null;
    final algo = algorithm == null
        ? 'SHA-1'
        : algorithm is String
        ? normalizeAlgorithm(algorithm)
        : null;
    final size = digits ?? 6;
    final seconds = period ?? OtpRules.defaultPeriod;
    final count = counter ?? 0;
    if (type == null ||
        algo == null ||
        secret is! String ||
        size is! int ||
        seconds is! int ||
        count is! int) {
      return null;
    }
    final account = createAccount(
      kind: type,
      issuer: issuer is String ? issuer : '',
      label: label is String ? label : '',
      secret: secret,
      algorithm: algo,
      digits: size,
      period: seconds,
      counter: count,
      pinned: pinned,
      qrContent: qrContent,
    );
    return account.isUsable ? account : null;
  }

  static final _kinds = OtpKind.values.asNameMap();

  /// The stored spelling of an `algorithm` value, or null when it isn't
  /// supported.
  static String? normalizeAlgorithm(String raw) =>
      switch (raw.toUpperCase().replaceAll('-', '')) {
        'SHA1' => 'SHA-1',
        'SHA256' => 'SHA-256',
        'SHA512' => 'SHA-512',
        _ => null,
      };

  /// The account in an `otpauth://` URI, or null when it isn't a supported
  /// setup URI with a usable secret. Steam accounts come as
  /// `otpauth://steam/` or as `otpauth://totp/` with `encoder=steam`.
  static Account? parse(String raw) {
    final text = raw.trim();
    try {
      final uri = Uri.parse(text);
      if (uri.scheme.toLowerCase() != 'otpauth') return null;
      // Reading the parts decodes their escapes, which fails on bad UTF-8.
      final query = uri.queryParameters;
      final host = uri.host.toLowerCase();
      final steam = query['encoder']?.toLowerCase() == 'steam';
      final (issuer, label) = splitLabel(
        uri.pathSegments.join('/'),
        query['issuer'] ?? '',
      );
      return fromFields(
        kind: host == 'totp' && steam ? 'steam' : host,
        issuer: issuer,
        label: label,
        secret: query['secret'],
        algorithm: query['algorithm'],
        digits: _number(query['digits']),
        period: _number(query['period']),
        counter: _number(query['counter']),
        qrContent: text,
      );
    } on FormatException {
      return null;
    }
  }

  /// A missing value stays null so it takes its default. Text that isn't a
  /// number becomes a value no account accepts.
  static Object? _number(String? value) =>
      value == null ? null : int.tryParse(value) ?? value;

  /// Splits a label such as `Issuer:Account` into the issuer and the account
  /// name. A given [issuer] wins over the label's own prefix.
  static (String, String) splitLabel(String path, String issuer) {
    final given = issuer.trim();
    if (given.isNotEmpty && path.startsWith('$given:')) {
      return (given, path.substring(given.length + 1).trim());
    }
    final colon = path.indexOf(':');
    if (colon < 0) return (given, path.trim());
    final prefix = path.substring(0, colon).trim();
    return (given.isEmpty ? prefix : given, path.substring(colon + 1).trim());
  }
}
