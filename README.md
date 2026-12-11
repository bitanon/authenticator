![Bitanon Authenticator](brand/banners/readme-banner-1280x320.png)

Two-step sign-in codes, sealed on your device.
Your accounts stay in encrypted vaults on your device, and the app sends them nowhere. You move them with encrypted backups you save, or export QR codes you choose to show.

- TOTP, HOTP and Steam Guard codes
- Encrypted vaults under one passphrase
- Works offline and collects nothing
- Import from Aegis, 2FAS, Bitwarden, andOTP and Ente Auth
- Encrypted backups you keep
- Android, iOS, macOS, Windows, Linux and the web

## Download

Get the latest packages from [Releases](https://github.com/bitanon/authenticator/releases/latest).

| Platform | Packages                                                         |
| -------- | ---------------------------------------------------------------- |
| Android  | ARMv7, ARM64 and x86-64 APKs                                     |
| macOS    | Universal Intel and Apple silicon ZIP and DMG                    |
| Windows  | x64 installer and portable ZIP                                   |
| Linux    | amd64 Debian package and portable archive, for glibc 2.38 and up |
| Web      | ZIP containing the static site                                   |

The macOS and Windows packages aren't signed by Apple or Microsoft yet: [installing](docs/guide/platforms.md#installing) explains the first launch. iOS comes later, through the App Store.

## Documentation

**Using the app**
- [Getting started](docs/guide/getting-started.md): first run, vaults and adding accounts
- [Accounts](docs/guide/accounts.md): codes, search, export and Archived accounts
- [Backup and restore](docs/guide/backup-restore.md): backup files, the restore wizard and merging
- [Security](docs/guide/security.md): encryption, auto-lock, biometrics and the clipboard
- [Platforms](docs/guide/platforms.md): support, layouts, keyboard shortcuts and accessibility
- [Privacy](docs/guide/privacy.md): the privacy policy

**Working on the code**
- [Architecture](docs/develop/architecture.md): folders, import rules and the UI rule
- [Formats](docs/develop/formats.md): the sealed envelope, stored data and backup files
- [Vault security](docs/develop/vault-security.md): the key, the session, biometric unlock, backups and the limits
- [Building](docs/develop/building.md): toolchains, the web build, CI and signing
- [Releasing](docs/develop/releasing.md): release steps and smoke checks
- [AGENTS.md](AGENTS.md): conventions for contributors and coding agents

## Build from source

```sh
flutter pub get
flutter run
dart run tool/verify.dart
```

You need Flutter 3.50 or later. See [building](docs/develop/building.md) for each platform, the web build and signing.

## Security, privacy and license

- Report vulnerabilities privately, as [SECURITY.md](SECURITY.md) describes.
- The app collects nothing. See [privacy](docs/guide/privacy.md).
- BSD 3-Clause License. See [LICENSE](LICENSE).
