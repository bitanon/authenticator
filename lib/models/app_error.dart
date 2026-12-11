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

  /// Wrong passphrases were entered, so the app waits a moment before
  /// checking another.
  static const tooManyTries = AppError._(
    'Too many tries. Wait a moment, then try again.',
  );

  /// A file, or stored data, in a format the app can't read.
  static const unsupportedFile = AppError._(
    "Bitanon can't read this file. Choose a supported file and try again.",
  );

  /// A file, or stored data, saved by a later version of the app. It is
  /// left as it is, never taken for damage, so an update can open it.
  static const newerVersion = AppError._(
    'This was saved by a newer version of Bitanon. Update the app, then '
    'try again.',
  );

  /// More data than an import file, the vaults or a backup may hold.
  static const tooLarge = AppError._(
    "It's too large. Import files can be up to 8 MB, and your vaults and "
    'backups up to 64 MB.',
  );

  /// An import file or pasted links with more accounts than one import may
  /// add.
  static const tooManyAccounts = AppError._(
    'This holds more than 1,000 accounts. Split it into smaller parts and '
    'import each one.',
  );

  /// Pasted text with no setup link in it.
  static const noSetupLink = AppError._(
    'No setup link found. Paste a link that starts with otpauth:// or '
    'otpauth-migration://.',
  );

  /// An image with no QR code the app can use.
  static const noQrCode = AppError._(
    'No QR code Bitanon can use was found in this image. Choose another '
    'image, or paste the setup link instead.',
  );

  /// Pasted setup links that hold no account the app can add.
  static const unusableLinks = AppError._(
    "Bitanon can't add the accounts in this link. Check that it was copied "
    'whole and try again.',
  );

  /// A change that would leave more vaults than the app holds.
  static const tooManyVaults = AppError._(
    'Bitanon holds up to 128 vaults, archived ones included. Delete an '
    'archived vault forever to make room.',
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

  /// The biometric check on first run failed or was cancelled, so the
  /// passphrase wasn't set.
  static const biometricSetupFailed = AppError._(
    "The biometric check didn't finish. Try again, or turn off biometric "
    'unlock.',
  );

  /// A biometric check that stands in for the passphrase failed or was
  /// cancelled.
  static const biometricNotPassed = AppError._(
    "The biometric check didn't pass. Try again, or enter the passphrase.",
  );

  /// This device can't keep the key behind a biometric check, as when it
  /// has no biometrics set up.
  static const biometricUnavailable = AppError._(
    'Biometric unlock is unavailable on this device.',
  );

  /// The key cached for biometric unlock is gone or no longer opens the
  /// vaults, so biometric unlock was turned off.
  static const biometricStopped = AppError._(
    'Biometric unlock stopped working and is now off. Enter your '
    'passphrase, then turn it on again in Settings.',
  );

  /// The app locked while a change was waiting.
  static const sessionChanged = AppError._(
    'Bitanon locked before this finished. Unlock it and try again.',
  );

  /// The message for any error that isn't an [AppError].
  static const unexpectedMessage = 'Something went wrong. Try again.';

  /// The message to show for [error].
  static String messageFor(Object error) =>
      error is AppError ? error.message : unexpectedMessage;

  @override
  String toString() => message;
}
