# Bitanon Authenticator

Bitanon is a Flutter app for two-step sign-in codes: time-based (TOTP), counter-based (HOTP) and Steam Guard. Accounts live in encrypted vaults on your device and move between devices only in encrypted backups you save.

See [features](docs/features.md) for everything the app does, and [restore and trash](docs/restore.md) for how backups, merging and deletion work.

## Get started

1. Choose your passphrase, or select **Restore from backup**. One passphrase opens all your vaults. It needs at least 8 characters with a letter, a number and a symbol. Several unrelated words make a strong one. Bitanon can't recover a lost passphrase.
2. Select **Add account** to scan a QR code, enter a setup key, or import a file from Aegis, 2FAS, Bitwarden, andOTP or Ente Auth.
3. Select an account to copy its code; on wide windows its details open beside the list. Search finds accounts even with a typo, and Ctrl+K (Cmd+K on Apple devices) opens the command palette.

Add vaults to keep groups of accounts apart, such as work and family. Biometric unlock is optional on Android 9 and later, iOS and macOS. Deleted accounts go to a trash and archived vaults to Archived vaults, and both stay recoverable until you delete them forever.

## Security

- Every vault, its name included, is encrypted with AES-256-GCM under a key derived from the passphrase with Argon2id (64 MiB, 3 passes).
- The app locks after 2 minutes without input or in the background. You can choose 30 seconds to 5 minutes, or lock as soon as you leave the app. Locking overwrites the key in memory.
- Copied codes and setup keys are cleared from the clipboard after 30 seconds and kept out of clipboard history where the platform allows.
- Codes follow network time, so a wrong device clock doesn't break them. Android 13 and later and the web use time they already have. Elsewhere the app reads the time from cloudflare.com over HTTPS at most once an hour, its only request to another site. It sends no cookies and nothing from your vaults, but Cloudflare sees your IP address.
- Biometric unlock keeps the app's key in the system's secure storage. The passphrase is never stored.
- Android blocks screenshots, Windows and macOS keep the window out of screen capture and sharing, and iOS and Android hide the app in the app switcher.
- Only the settings, whether biometric unlock is on, the wrong-passphrase count and when you last backed up are stored unencrypted. Vaults stay on the device: Android cloud backup and device transfer are turned off, and on the web, clearing site data removes them.

## Back up and restore

**Back up all vaults** saves every vault, archived ones included, in one encrypted `.anon` file that opens with your passphrase. Each backup is checked before it is saved, and a banner reminds you when something has changed since the last backup.

**Restore from backup** opens a wizard where you choose which vaults and accounts to bring, and whether to merge each vault or add it as a copy. Merging never brings back accounts you deleted. On a new device, the backup's passphrase becomes the app's.

## Develop

Use Flutter 3.50 or later with Dart 3.14 or later.

```sh
flutter pub get
flutter run
dart run tool/verify.dart
```

`tool/verify.dart` runs every check CI runs. `git config core.hooksPath .githooks` runs the quick ones before each commit, and `dart run tool/bump_version.dart` changes the version.

`lib/app` handles startup, the shell and navigation. `lib/vault` holds everything the app stores: the models, the encryption, storage, the session and the actions that change the vaults. `lib/features` holds the screens for accounts, backup, settings, unlock and vaults, with the code engine and imports under accounts. `lib/shared` provides the theme, layout, icons and reusable widgets. See [AGENTS.md](AGENTS.md) for conventions and [decisions](docs/decisions.md) for why things are the way they are.

For the web build, prepare the scanner, fonts and key worker first, as [platform setup](SETUP.md) describes.

## Build and distribute

The **Test** workflow checks formatting, analysis, consistency, dependency advisories and the web build, and runs the tests on Linux, Windows and macOS. **Build packages** uses the pinned SDK and dependency lockfile. It runs manually or from a version tag such as `v1.0.0`, signs each platform whose secrets are set, and stages tag builds as a GitHub release draft with SHA-256 checksums and build provenance. Check a download with `gh attestation verify <file> -R bitanon/authenticator`.

| Platform | Packages                                                 |
| -------- | -------------------------------------------------------- |
| Android  | ARMv7, ARM64 and x86-64 APKs, plus an Android App Bundle |
| iOS      | Signed IPA for TestFlight, or an unsigned app archive    |
| macOS    | Universal Intel and Apple silicon ZIP and DMG            |
| Windows  | x64 installer and portable ZIP                           |
| Linux    | amd64 Debian package and portable archive                |
| Web      | ZIP containing the static site                           |

On macOS, open the DMG and drag Authenticator into Applications. On Debian or Ubuntu, install the package with `sudo apt install ./Authenticator-Linux-*.deb`. Serve the web build over HTTPS with the headers in [platform setup](SETUP.md).

See [platform setup](SETUP.md) for signing configuration and release smoke checks.

## Security and privacy

Report vulnerabilities privately, as [the security policy](SECURITY.md) describes. The app collects nothing; see [privacy](docs/privacy.md).

## License

BSD 3-Clause. See [LICENSE](LICENSE).
