/// A failure the user can act on, with the one message the app shows for it.
///
/// The data and application layers throw these. Any other error is
/// unexpected and shows [unexpectedMessage].
final class AppError implements Exception {
  const AppError._(this.message);

  /// Input that breaks a rule, described in the rule's own words.
  const AppError.invalidInput(this.message);

  /// What the user sees.
  final String message;

  /// A passphrase or file password that doesn't open what it was given for.
  static const wrongCredential = AppError._(
    "That doesn't match. Check it and try again.",
  );

  /// The stored vaults changed since this change was prepared.
  static const staleRevision = AppError._(
    'Your vaults changed in another window. Try again.',
  );

  /// Wrong passphrases were entered for this vault, so it waits a moment
  /// before checking another.
  static const tooManyTries = AppError._(
    'Too many tries. Wait a moment, then try again.',
  );

  /// A file, or stored data, in a format the app can't read.
  static const unsupportedFile = AppError._(
    "Bitanon can't read this file. Choose a supported file and try again.",
  );

  /// More data than a vault, an import file or a backup may hold.
  static const tooLarge = AppError._(
    "It's too large. Vaults and import files can be up to 8 MB, "
    'and full backups up to 64 MB.',
  );

  /// An import file with more accounts than one import may add.
  static const tooManyAccounts = AppError._(
    'This file holds more than 1,000 accounts. Split it into smaller files '
    'and import each one.',
  );

  /// An encrypted file that needs its password before it can be read.
  static const needsPassword = AppError._(
    'This file is encrypted. Enter its password.',
  );

  /// Something that is already there.
  static const duplicate = AppError._('Already in this vault.');

  /// The device storage couldn't be read or written.
  static const storageUnavailable = AppError._(
    "Bitanon can't reach its storage on this device. "
    'Restart the app and try again.',
  );

  /// The stored vaults are there but can't be read, such as after damage
  /// to the files. The app offers to set them aside and start over.
  static const storageDamaged = AppError._(
    "Bitanon can't read its saved vaults. They may be damaged.",
  );

  /// The biometric check to turn on biometric unlock failed or was
  /// cancelled, so it stays off.
  static const biometricCheckFailed = AppError._(
    "The biometric check didn't finish, so biometric unlock is off. "
    'Try again.',
  );

  /// The biometric check for a new vault failed or was cancelled, so the
  /// vault wasn't created.
  static const biometricSetupFailed = AppError._(
    "The biometric check didn't finish. Try again, or turn off biometric "
    'unlock.',
  );

  /// A biometric check that stands in for a vault's passphrase failed or
  /// was cancelled.
  static const biometricNotPassed = AppError._(
    "The biometric check didn't pass. Try again, or enter the passphrase.",
  );

  /// The key cached for biometric unlock is gone or no longer opens the
  /// vault, so biometric unlock was turned off.
  static const biometricStopped = AppError._(
    'Biometric unlock stopped working for this vault and is now off. '
    'Enter the passphrase, then turn it on again in Settings.',
  );

  /// This device's key for a vault doesn't open its backup, which was made
  /// under an earlier passphrase.
  static const olderPassphrase = AppError._(
    'This backup was made under an earlier passphrase. Enter the '
    'passphrase the vault had then.',
  );

  /// The vault was locked or switched while a change was waiting.
  static const sessionChanged = AppError._(
    'The vault was locked or changed. Open it and try again.',
  );

  /// The message for any error that isn't an [AppError].
  static const unexpectedMessage = 'Something went wrong. Try again.';

  /// The message to show for [error].
  static String messageFor(Object error) =>
      error is AppError ? error.message : unexpectedMessage;

  @override
  String toString() => message;
}
