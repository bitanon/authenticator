import 'account.dart';
import 'otpauth.dart';

Account manualAccount({
  required String issuerInput,
  required String labelInput,
  required String secretInput,
  required int period,
  required int digits,
  required String algorithm,
}) {
  final issuer = issuerInput.trim();
  return Account(
    id: 'm${DateTime.now().millisecondsSinceEpoch}',
    issuer: issuer,
    label: labelInput.trim().isEmpty ? issuer : labelInput.trim(),
    secret: secretInput.replaceAll(RegExp(r'\s'), '').toUpperCase(),
    logo: issuer.toLowerCase(),
    color: OtpAuth.colorForIssuer(issuer),
    period: period,
    digits: digits,
    algorithm: algorithm,
  );
}
