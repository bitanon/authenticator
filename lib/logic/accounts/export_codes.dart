import '../../models/account.dart';
import 'ga_migration.dart';
import 'otpauth.dart';

/// The QR codes that export [accounts]: a setup link for one account, or
/// Google Authenticator transfer codes for several, with how many accounts
/// can't go in a transfer code, such as Steam accounts.
({List<String> codes, int skipped}) exportCodes(List<Account> accounts) {
  if (accounts.length == 1) {
    return (codes: [OtpAuth.setupUri(accounts.single).toString()], skipped: 0);
  }
  final encoded = GoogleAuthMigration.encode(accounts);
  return (codes: encoded.codes, skipped: encoded.skipped.length);
}

/// Whether [accounts] give at least one QR code. A transfer code leaves
/// out accounts it can't hold, so some vaults give none.
bool hasExportCodes(List<Account> accounts) =>
    accounts.length == 1 || accounts.any(GoogleAuthMigration.fits);
