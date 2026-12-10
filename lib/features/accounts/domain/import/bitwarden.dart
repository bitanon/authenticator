import '../../../../shared/errors.dart';
import '../../../../vault/model/account.dart';
import '../otpauth.dart';

/// Reads the codes in a plain Bitwarden export: each item's `login.totp`,
/// given as an `otpauth://` URI, a `steam://` secret or a bare secret.
/// Passwords and every other field are ignored. Items without a code are
/// left out, and codes that can't be used come back as null.
List<Account?> readBitwarden(Map<String, Object?> json) {
  // Exports protected by Bitwarden's own encryption aren't supported.
  if (json['encrypted'] == true || json['passwordProtected'] == true) {
    throw AppError.unsupportedFile;
  }
  final items = json['items'];
  if (items is! List<Object?>) throw AppError.unsupportedFile;
  return [
    for (final item in items)
      if (item
          case final Map<String, Object?> fields &&
              {'login': {'totp': final String totp}}
          when totp.trim().isNotEmpty)
        _item(fields, totp.trim()),
  ];
}

Account? _item(Map<String, Object?> item, String totp) {
  final lower = totp.toLowerCase();
  if (lower.startsWith('otpauth://')) return OtpAuth.parse(totp);
  final login = item['login'];
  final steam = lower.startsWith('steam://');
  return OtpAuth.fromFields(
    kind: steam ? 'steam' : 'totp',
    issuer: item['name'],
    label: login is Map<String, Object?> ? login['username'] : null,
    secret: steam ? totp.substring('steam://'.length) : totp,
  );
}
