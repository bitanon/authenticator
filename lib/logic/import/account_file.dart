import 'dart:convert';

import '../../models/account.dart';
import '../../models/app_error.dart';
import '../../vault/rules/account_rules.dart';
import '../accounts/ga_migration.dart';
import '../accounts/otpauth.dart';
import 'aegis.dart';
import 'and_otp.dart';
import 'bitwarden.dart';
import 'two_fas.dart';

/// What an import file held: the accounts read from it, how many entries
/// couldn't be used, and whether the file was encrypted.
typedef AccountFile = ({List<Account> accounts, int skipped, bool encrypted});

/// The longest import file read, the same limit as a vault.
const maxAccountFileLength = 8 * 1024 * 1024;

/// Reads the accounts in an export from another app: Aegis or 2FAS, plain or
/// encrypted; a plain Bitwarden or andOTP export; or `otpauth://` lines, as
/// Ente Auth exports them. Google Authenticator transfer URIs may be among
/// the lines.
///
/// Throws [AppError.needsPassword] for an encrypted file without [password],
/// [AppError.wrongCredential] when [password] doesn't open it,
/// [AppError.tooLarge] past [maxAccountFileLength],
/// [AppError.tooManyAccounts] past [maxImportAccounts] entries, and
/// [AppError.unsupportedFile] for anything else it can't read.
Future<AccountFile> parseAccountFile(String text, {String? password}) async {
  if (text.length > maxAccountFileLength) throw AppError.tooLarge;
  // A leading byte order mark, which some apps write, isn't part of the text.
  final body = (text.startsWith('\uFEFF') ? text.substring(1) : text).trim();
  try {
    if (!body.startsWith('{') && !body.startsWith('[')) return _lines(body);
    return switch (jsonDecode(body)) {
      final Map<String, Object?> map when map.containsKey('db') => _found(
        await readAegis(map, password),
        encrypted: map['db'] is String,
      ),
      final Map<String, Object?> map when map.containsKey('schemaVersion') =>
        _found(
          await readTwoFas(map, password),
          encrypted: map['servicesEncrypted'] is String,
        ),
      final Map<String, Object?> map when map['items'] is List => _found(
        readBitwarden(map),
      ),
      final List<Object?> list => _found(readAndOtp(list)),
      _ => throw AppError.unsupportedFile,
    };
  } on FormatException {
    throw AppError.unsupportedFile;
  } on ArgumentError {
    // The crypto libraries reject malformed parameters this way.
    throw AppError.unsupportedFile;
  }
}

AccountFile _found(List<Account?> entries, {bool encrypted = false}) {
  if (entries.length > maxImportAccounts) throw AppError.tooManyAccounts;
  final accounts = [for (final entry in entries) ?entry];
  return (
    accounts: accounts,
    skipped: entries.length - accounts.length,
    encrypted: encrypted,
  );
}

AccountFile _lines(String body) {
  final accounts = <Account>[];
  var skipped = 0;
  var found = false;
  for (final raw in const LineSplitter().convert(body)) {
    final line = raw.trim();
    final lower = line.toLowerCase();
    if (lower.startsWith('otpauth-migration:')) {
      found = true;
      final part = GoogleAuthMigration.parsePart(line);
      accounts.addAll(part?.accounts ?? const []);
      skipped += part?.skipped ?? 1;
      if (accounts.length + skipped > maxImportAccounts) {
        throw AppError.tooManyAccounts;
      }
    } else if (lower.startsWith('otpauth:')) {
      found = true;
      if (accounts.length + skipped >= maxImportAccounts) {
        throw AppError.tooManyAccounts;
      }
      final account = OtpAuth.parse(line);
      if (account == null) {
        skipped++;
      } else {
        accounts.add(account);
      }
    }
  }
  if (!found) throw AppError.unsupportedFile;
  return (accounts: accounts, skipped: skipped, encrypted: false);
}
