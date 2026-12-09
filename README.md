# Bitanon Authenticator

Bitanon is a Flutter app for time-based one-time passwords (TOTP). Organize accounts in encrypted vaults and move them between devices with encrypted backups.

## Get started

1. Name your first vault and save its passphrase, or select **Restore from backup** during setup. Bitanon suggests a random passphrase. You can choose your own with at least 10 characters, including an uppercase letter, a lowercase letter, a number and a punctuation mark.
2. Select **Add account** to scan a setup QR code, enter a setup key, or import a Google Authenticator migration QR.
3. Find an account with search and copy its current code. Open the account to see its details. Showing the setup key or setup QR asks for the vault passphrase again.

Select the vault name to return to **Your vaults**. The vault menu lets you rename, merge or delete a vault. Opening another vault replaces the current unlocked session. Each vault has its own passphrase, with optional biometric unlock on Android, iOS and macOS.

Camera scanning is available on Android, iOS, macOS and supported web browsers. On Windows and Linux, use manual setup.

## Security

- Each vault is encrypted with AES-256-GCM under a key derived from its passphrase with Argon2id (64 MiB, 3 passes). The encrypted data is bound to its vault ID. Bitanon cannot recover a lost passphrase. A short passphrase only resists guessing if it is not a common word or pattern, so prefer the suggested one or several unrelated words.
- All vaults are saved together as one revision, so an interrupted or competing write never leaves a partial change.
- An unlocked vault locks after two minutes without input, and after the app has been in the background for the **Auto-lock after** time. Locking closes the session and overwrites its key in memory.
- Copied codes and setup keys are cleared from the clipboard after 30 seconds, unless you have copied something else since.
- Biometric unlock caches the vault key in OS secure storage after you consent. The passphrase is never stored. Turning off biometric unlock or changing the passphrase removes the cached key.
- Vault names are visible in the locked vault list and are stored unencrypted. Bitanon keeps vaults on the device. Android backup and device transfer exclude them. On the web, clearing site data removes them from that browser.

## Back up and restore

**Back up this vault** saves an encrypted `.anon` file with no additional prompt. It opens with the vault passphrase in use when it was saved, including after you change that passphrase in the app. **Back up all vaults** saves an encrypted ZIP with a generated password. Store the ZIP password and your vault passphrases securely. You need both to restore from a ZIP.

Use **Verify backup** to check a file and your credentials without changing anything. See [vault restore and merge](docs/vault-merge.md) for restore choices, file limits, visible metadata, and recovery of deleted accounts.

Earlier releases used a six-digit PIN and a different file format. This version does not read their vaults or backups, and it installs alongside them under its own app identity. Add those accounts again from the old app or each service's recovery process, then confirm a sign-in with each one before you retire the old app.

## Develop

Use Flutter 3.50 or later with Dart 3.14 or later.

```sh
flutter pub get
flutter run
flutter analyze
```

The app uses a feature-first layout. `lib/app` handles composition and navigation. `lib/features` contains accounts, backups, settings, unlock and vaults. Each feature owns its UI and the rules and storage it needs. `lib/shared` provides reusable UI, theme and time helpers. See [AGENTS.md](AGENTS.md) for repository conventions.

For web development, prepare the scanner and worker using [platform setup](SETUP.md).

## Build and distribute

The **Test** workflow runs analysis and dependency advisory checks. **Build packages** uses the pinned SDK and dependency lockfile. It runs manually or from a `v2` tag and stages tag builds as a GitHub release draft for signing and device checks.

| Platform | Packages                                                 |
| -------- | -------------------------------------------------------- |
| Android  | ARMv7, ARM64 and x86-64 APKs, plus an Android App Bundle |
| iOS      | Unsigned ARM64 app archive                               |
| macOS    | Universal Intel and Apple silicon ZIP and DMG            |
| Windows  | x64 installer and portable ZIP                           |
| Linux    | amd64 Debian package and portable archive                |
| Web      | ZIP containing the static site                           |

On macOS, open the DMG and drag Authenticator into Applications. On Debian or Ubuntu, install the package with `sudo apt install ./Authenticator-Linux-*.deb`. Serve the web build over HTTPS.

See [platform setup](SETUP.md) for signing configuration and release smoke checks.
