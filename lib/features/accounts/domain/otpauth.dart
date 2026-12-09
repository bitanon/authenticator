import 'package:material_ui/material_ui.dart';

import '../../../shared/theme.dart';
import 'account.dart';
import 'totp.dart';

/// Parses `otpauth://totp/...` URIs (the QR/manual format) into [Account]s,
/// and assigns a deterministic brand color.
class OtpAuth {
  OtpAuth._();

  /// A spread of pleasant brand-ish colors; chosen deterministically per issuer
  /// so the same service always gets the same tile color.
  static const List<Color> _palette = [
    Color(0xFF4285F4),
    Color(0xFF1652F0),
    Color(0xFFFF9900),
    Color(0xFF0061FF),
    Color(0xFF5865F2),
    Color(0xFFF6821F),
    Color(0xFFA259FF),
    Color(0xFFF0B90B),
    Color(0xFF611F69),
    Color(0xFF635BFF),
    Color(0xFF0070E0),
    Color(0xFF9146FF),
    Color(0xFF34D399),
    Color(0xFFF43F5E),
    Color(0xFF6366F1),
  ];

  static Color colorForIssuer(String issuer) =>
      stableColor(issuer.toLowerCase(), _palette);

  static Uri setupUri(Account account) => _setupUri(
    issuer: account.issuer,
    label: account.label,
    secret: account.secret,
    algorithm: account.algorithm,
    digits: account.digits,
    period: account.period,
  );

  static Uri _setupUri({
    required String issuer,
    required String label,
    required String secret,
    required String algorithm,
    required int digits,
    required int period,
  }) => Uri(
    scheme: 'otpauth',
    host: 'totp',
    pathSegments: ['$issuer:$label'],
    queryParameters: {
      'secret': secret,
      'issuer': issuer,
      'algorithm': algorithm.replaceAll('-', ''),
      'digits': '$digits',
      'period': '$period',
    },
  );

  static Account createAccount({
    required String issuer,
    required String label,
    required String secret,
    required String algorithm,
    required int digits,
    required int period,
    String? qrContent,
  }) {
    final normalizedSecret = secret.replaceAll(RegExp(r'\s'), '').toUpperCase();
    final accountId = accountIdFromQr(
      qrContent ??
          _setupUri(
            issuer: issuer,
            label: label,
            secret: normalizedSecret,
            algorithm: algorithm,
            digits: digits,
            period: period,
          ).toString(),
    );
    return Account(
      id: accountId,
      issuer: issuer,
      label: label,
      secret: normalizedSecret,
      logo: issuer.toLowerCase(),
      color: colorForIssuer(issuer),
      period: period,
      digits: digits,
      algorithm: algorithm,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// The stored spelling of an otpauth `algorithm` value, or null when it
  /// is not supported.
  static String? normalizeAlgorithm(String raw) =>
      switch (raw.toUpperCase().replaceAll('-', '')) {
        'SHA1' => 'SHA-1',
        'SHA256' => 'SHA-256',
        'SHA512' => 'SHA-512',
        _ => null,
      };

  /// Returns an [Account] from an otpauth URI, or null if it isn't a valid
  /// TOTP setup URI with a usable secret.
  static Account? parse(String raw) {
    try {
      return _parse(Uri.parse(raw.trim()), raw);
    } on FormatException {
      return null;
    }
  }

  static Account? _parse(Uri uri, String qrContent) {
    if (uri.scheme.toLowerCase() != 'otpauth') return null;
    if (uri.host.toLowerCase() != 'totp') return null; // HOTP not supported

    final secret = uri.queryParameters['secret'] ?? '';
    if (!Totp.isValidSecret(secret)) return null;

    // Path is "/Issuer:Account" or "/Account".
    final path = uri.pathSegments.join('/');
    String issuer = uri.queryParameters['issuer'] ?? '';
    String label = path;
    if (path.contains(':')) {
      final parts = path.split(':');
      if (issuer.isEmpty) issuer = parts.first.trim();
      label = parts.sublist(1).join(':').trim();
    }
    if (issuer.isEmpty) issuer = label.isEmpty ? 'Account' : label;

    final parameters = uri.queryParameters;
    final digits = int.tryParse(parameters['digits'] ?? '6');
    final period = int.tryParse(parameters['period'] ?? '30');
    final algorithm = normalizeAlgorithm(parameters['algorithm'] ?? 'SHA1');

    if (period == null ||
        period <= 0 ||
        digits == null ||
        !Totp.digitOptions.contains(digits) ||
        algorithm == null) {
      return null;
    }
    return createAccount(
      qrContent: qrContent,
      issuer: issuer,
      label: label.isEmpty ? issuer : label,
      secret: secret,
      period: period,
      digits: digits,
      algorithm: algorithm,
    );
  }
}

Account manualAccount({
  required String issuerInput,
  required String labelInput,
  required String secretInput,
  required int period,
  required int digits,
  required String algorithm,
}) {
  final issuer = issuerInput.trim();
  return OtpAuth.createAccount(
    issuer: issuer,
    label: labelInput.trim().isEmpty ? issuer : labelInput.trim(),
    secret: secretInput,
    period: period,
    digits: digits,
    algorithm: algorithm,
  );
}
