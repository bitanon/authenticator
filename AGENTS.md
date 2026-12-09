# Working on Bitanon Authenticator

## Project layout

- `lib/app/` wires startup, navigation, lifecycle and the app controller.
- `lib/features/accounts/` owns TOTP, account setup, import and account details.
- `lib/features/vault/` owns vault records, encrypted persistence, merging and vault screens.
- `lib/features/unlock/` owns onboarding, passphrase entry and biometric unlock.
- `lib/features/backup/` owns the ZIP backup format, file picker and export and restore flows.
- `lib/features/settings/` owns settings screens and security preferences.
- `lib/shared/` contains reusable UI, theme and time utilities. Keep it independent of the app and features.

Keep one cohesive module per file, such as a screen with its private widgets, rather than a file per small widget. Put new code in the feature that owns the behavior. Use presentation, application, domain and data folders where they help make responsibilities clear. Keep domain rules independent of screen state, navigation and storage. Reuse the existing theme and widgets and keep UI specific to a feature close to its screens.

## UI conventions

- Read design tokens with `context.theme`. `AppTheme.material` styles the stock Material widgets, so use FilledButton, OutlinedButton, TextButton, TextField, SegmentedButton and AlertDialog directly rather than wrapping them.
- Use the shared helpers in `lib/shared`: `BackPage` for pushed screens, `showAppSheet` for sheets, `ChoiceField` for a labelled segmented choice, `confirm` for yes/no questions and `runAction` to report a failed action with a toast.

## Vault and account changes

- There is one vault format: an Argon2id key and an AES-256-GCM envelope bound to the vault ID. Older PIN-era data is not supported. A change to the envelope, the payload schema or the key derivation parameters needs a new version number and a migration plan. The app and the web worker share `derive_vault_key.dart`.
- Keep passphrases, setup keys, codes and decrypted payloads out of logs.
- Route vault mutations through the controller's write queue and save them as one revision.
- Use stable vault IDs for restore matching. Account merges match by account ID and retain the destination on a timestamp tie. Update [the merge guide](docs/vault-merge.md) when restore or merge behavior changes.

## Verification

Use Flutter 3.50 or later with Dart 3.14 or later. Run `flutter pub get`, format changed Dart files with `dart format`, and run `flutter analyze`. The automated tests were removed while the app design settles; add them back with it. Use [platform setup](SETUP.md) for signed builds and platform smoke checks.
