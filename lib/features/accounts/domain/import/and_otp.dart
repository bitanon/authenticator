import '../../../../vault/model/account.dart';
import '../otpauth.dart';

/// Reads a plain andOTP backup, a JSON list of entries. Entries that can't
/// be used come back as null.
List<Account?> readAndOtp(List<Object?> json) => [
  for (final entry in json) _entry(entry),
];

Account? _entry(Object? entry) {
  if (entry is! Map<String, Object?>) return null;
  var issuer = entry['issuer'];
  var label = entry['label'];
  // Older backups have no issuer and name entries "Issuer - account".
  if ((issuer is! String || issuer.trim().isEmpty) && label is String) {
    final at = label.indexOf(' - ');
    if (at > 0) {
      issuer = label.substring(0, at);
      label = label.substring(at + 3);
    }
  }
  return OtpAuth.fromFields(
    kind: entry['type'],
    issuer: issuer,
    label: label,
    secret: entry['secret'],
    algorithm: entry['algorithm'],
    digits: entry['digits'],
    period: entry['period'],
    counter: entry['counter'],
  );
}
