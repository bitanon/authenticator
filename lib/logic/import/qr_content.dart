import '../../models/account.dart';
import '../../models/app_error.dart';
import '../../vault/rules/account_rules.dart';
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

/// The first of [values], the QR codes found in one image, that holds
/// accounts Bitanon can add, or null when none does.
QrContent? firstQrContent(Iterable<String> values) {
  for (final value in values) {
    if (readQrContent(value) case final content?) return content;
  }
  return null;
}

/// What pasted setup links hold: their accounts, how many links or entries
/// couldn't be used, and how many [parts] of a Google Authenticator export
/// of [total] parts were among them.
typedef SetupLinks = ({
  List<Account> accounts,
  int skipped,
  int parts,
  int total,
});

/// The accounts in [text]: setup links (`otpauth://`) and Google
/// Authenticator export links (`otpauth-migration://`), one to a line.
/// Other lines are ignored.
///
/// Throws [AppError.noSetupLink] when [text] holds no link,
/// [AppError.unusableLinks] when none of its links holds an account
/// Bitanon can add, and [AppError.tooManyAccounts] past
/// [maxImportAccounts].
SetupLinks readSetupLinks(String text) {
  final accounts = <Account>[];
  final parts = <int>{};
  var skipped = 0;
  var total = 1;
  var found = false;
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    final lower = line.toLowerCase();
    if (!lower.startsWith('otpauth:') &&
        !lower.startsWith('otpauth-migration:')) {
      continue;
    }
    found = true;
    final content = readQrContent(line);
    if (content == null) {
      skipped++;
      continue;
    }
    accounts.addAll(content.accounts);
    skipped += content.skipped;
    if (content.total > 1) {
      parts.add(content.part);
      total = content.total;
    }
    if (accounts.length + skipped > maxImportAccounts) {
      throw AppError.tooManyAccounts;
    }
  }
  if (!found) throw AppError.noSetupLink;
  if (accounts.isEmpty) throw AppError.unusableLinks;
  return (
    accounts: accounts,
    skipped: skipped,
    parts: parts.length,
    total: total,
  );
}
