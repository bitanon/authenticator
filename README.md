# Bitanon Authenticator

A local Flutter authenticator for time-based one-time passwords. Add an account manually, scan a setup QR, or import a Google Authenticator migration QR.

## Back up and restore

Open **Back up or restore vault** in Settings or use the download button above the account list. **Save encrypted file** opens the system save picker or the browser?s save dialog where supported. Other browsers use their download settings. Keep the six-digit PIN used at export time. Changing the vault PIN affects future backups.

To restore on another device, create a local vault, select **Import from file**, and enter the backup PIN when prompted. Restore merges accounts and skips duplicates. Treat exported files as sensitive because a six-digit PIN can be guessed offline.

## Development

Use Flutter 3.50 or later with Dart 3.14 or later. Run `flutter pub get`, `flutter analyze`, and `flutter test`. Launch the app with `flutter run`.

Application startup and navigation live in `lib/app`. The `accounts`, `vault`, `unlock`, `settings`, and `backup` folders under `lib/features` group domain logic, persistence, and views by responsibility. Reusable widgets, theme, and time updates live in `lib/shared`.

See [platform setup](SETUP.md) for release configuration.
