import '../../models/account.dart';
import '../accounts/ga_migration.dart';
import '../accounts/otpauth.dart';

/// What a scanned QR code holds: its accounts, how many entries it skipped,
/// and for a Google Authenticator export, which [part] of [total] it is
/// (counted from 0).
typedef QrContent = ({
  List<Account> accounts,
  int skipped,
  int part,
  int total,
});

/// The accounts in [raw], a setup link or a part of a Google Authenticator
/// export, or null when it holds none Bitanon can add.
QrContent? readQrContent(String raw) {
  final part = GoogleAuthMigration.parsePart(raw);
  final accounts = [
    ...?part?.accounts,
    if (part == null) ?OtpAuth.parse(raw),
  ];
  if (accounts.isEmpty) return null;
  return (
    accounts: accounts,
    skipped: part?.skipped ?? 0,
    part: part?.index ?? 0,
    total: part?.total ?? 1,
  );
}
