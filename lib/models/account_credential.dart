import 'dart:convert';

import 'package:hashlib/hashlib.dart' show sha256;

import 'account.dart';
import 'otp_rules.dart';

/// What makes an account the same credential: its kind, decoded secret,
/// algorithm, digits and, for time-based kinds, period.
typedef AccountCredential = (
  OtpKind kind,
  String secret,
  String algorithm,
  int digits,
  int period,
);

/// Identifies an account by its credential alone: the kind, the secret, the
/// algorithm, the digits and, for time-based kinds, the period. Names, the
/// counter and the pin are left out, so renaming, pinning or advancing a
/// counter never makes an account look new. Vaults record these for deleted
/// accounts.
String accountCredentialFingerprint(Account account) {
  final value = accountCredential(account);
  return sha256
      .string(
        jsonEncode([
          value?.$1.name,
          value?.$2,
          value?.$3,
          value?.$4,
          value?.$5,
        ]),
        utf8,
      )
      .hex();
}

/// The credential of [account], or null when its secret doesn't decode.
AccountCredential? accountCredential(Account account) {
  final secret = OtpRules.decodeSecret(account.secret);
  if (secret == null) return null;
  return (
    account.kind,
    base64Encode(secret),
    account.algorithm,
    account.digits,
    account.kind == OtpKind.hotp ? 0 : account.period,
  );
}
