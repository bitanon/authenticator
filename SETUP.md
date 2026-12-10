# Platform setup

## Android

Use the Android toolchain reported by `flutter doctor -v`. For a signed release, create the ignored `android/key.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. The keystore path is absolute or relative to `android/app`. Build with `flutter build appbundle --release`.

For CI signing, set `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` in the repository secrets. Builds without an upload keystore are unsigned.

Android cloud backup and device transfer are turned off for all app data. Move vaults to a new device with the app's own encrypted backups, then turn on biometric unlock again there.

The `INTERNET` permission serves only the time check against cloudflare.com, which runs when the system has no network time (always before Android 13).

## Apple platforms

For local signed builds, set your development team and signing identities in Xcode. Check camera access, Face ID on iOS and Keychain access on the signed app. The macOS sandbox grants access to files the user selects, and the network client entitlement allows only the time check against cloudflare.com. Both apps carry a privacy manifest (`PrivacyInfo.xcprivacy`) that declares no tracking and no collected data.

## Web

Prepare the files the repository doesn't hold, then build:

```sh
node tool/prepare_web.mjs
dart compile js -O2 tool/kdf_worker.dart -o web/kdf-worker.js
flutter build web --release --no-web-resources-cdn
```

`tool/prepare_web.mjs` downloads the pinned ZXing scanner and the fallback fonts the Flutter web engine uses for scripts and emoji that Geist doesn't cover, about 35 MiB in 728 files. Each file is checked against a pinned hash, the fonts against `tool/web_fonts.lock`. Browsers download only the fonts a page needs. After a Flutter upgrade changes the engine's font list, the script stops and asks you to run `node tool/prepare_web.mjs --update-fonts`, which records the new fonts' hashes. Review that change like any other dependency update.

Serve `build/web` on its own HTTPS origin. The page carries a strict content security policy, and everything it loads comes from that origin. A policy in the page can't stop other sites from framing it, so send these headers from the server:

```
Content-Security-Policy: frame-ancestors 'none'
X-Content-Type-Options: nosniff
Referrer-Policy: no-referrer
Permissions-Policy: camera=(self), microphone=(), geolocation=()
Cross-Origin-Opener-Policy: same-origin
Strict-Transport-Security: max-age=31536000
```

Serve `.wasm` files as `application/wasm`. The app corrects its clock from the `Date` header of its own origin, so keep the server's clock synced and don't strip that header.

## Windows

Install **C++ ATL for the x64/x86 build tools** for your MSVC version in Visual Studio Installer. The secure storage plugin needs the `atlstr.h` header from that component. Enable the nuget.org package source for native plugins, then run `flutter build windows --release`.

## Linux

Install the [Flutter Linux toolchain](https://docs.flutter.dev/platform-integration/linux/setup) and the native plugin dependencies listed in the [package workflow](.github/workflows/build-packages.yml). Run `flutter build linux --release` to produce the executable bundle. The workflow passes this bundle to [the Debian packaging script](packaging/linux/build-deb.sh). Linux and Windows unlock with the passphrase only and need no keyring.

## CI signing

Build packages signs each platform whose repository secrets are set and leaves the others unsigned. Store files as base64 (`base64 -i file`, or `[Convert]::ToBase64String([IO.File]::ReadAllBytes('file'))` in PowerShell).

| Platform | Secrets | Result |
| --- | --- | --- |
| Android | `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Signed APKs and App Bundle |
| iOS | `APPLE_TEAM_ID`, `IOS_DISTRIBUTION_CERTIFICATE_BASE64` and `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD` (an Apple Distribution `.p12`), `IOS_PROVISIONING_PROFILE_BASE64` (an App Store profile for `dev.bitanon.authenticator`) | A signed IPA. With the App Store Connect key below, tag builds also go to TestFlight |
| macOS | `APPLE_TEAM_ID`, `MACOS_DEVELOPER_ID_CERTIFICATE_BASE64` and `MACOS_DEVELOPER_ID_CERTIFICATE_PASSWORD` (a Developer ID Application `.p12`), optionally `MACOS_PROVISIONING_PROFILE_BASE64` (a Developer ID profile) | An app and DMG signed with the hardened runtime. With the App Store Connect key, both are notarized and stapled |
| Apple, shared | `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_BASE64` (the `.p8` file of an API key with the App Manager role) | TestFlight uploads and notarization |
| Windows | `WINDOWS_CERTIFICATE_BASE64` and `WINDOWS_CERTIFICATE_PASSWORD` (a code signing `.pfx`) | The app, its DLLs and the installer signed with SHA-256 and a timestamp |

Biometric unlock on macOS keeps keys in the data protection keychain. If the signed app can't save a key, add a Developer ID provisioning profile that includes the keychain access group.

Public code signing certificates for Windows now come with keys held in hardware or a cloud service, which a `.pfx` can't hold. With such a certificate, replace the two signtool steps with the provider's signing tool; the rest of the job stays.

Release drafts carry `SHA256SUMS` and a build provenance attestation for every file. Attestations need a public repository, or GitHub Enterprise Cloud for a private one.

## Release smoke checks

The packaging workflow stages candidate artifacts as a draft. Before publication, every package should be signed: set the CI signing secrets, or sign the unsigned candidates by hand and replace them in the draft, along with their lines in `SHA256SUMS`. Verify the signatures on the files that will actually be distributed, and check each against `SHA256SUMS` and `gh attestation verify <file> -R bitanon/authenticator`.

Install the packaged build on each shipping target and check:

- First run: set the passphrase, and on another install restore from a backup made on another platform, which then opens with the backup's passphrase.
- Vault switching without a prompt, locking, auto-lock and the lock button's countdown.
- Manual setup, and copying a live code.
- Network time: with the device clock set 3 minutes off and automatic time turned off, a code still matches another authenticator after the app starts or returns. Turning automatic time back on while the app is open keeps the codes right.
- Camera permission and scanning, and reading a QR code from an image (Android, iOS and macOS).
- Biometric enrollment and unlock (Android, iOS and macOS). Setting the passphrase with biometric unlock on and cancelling the check leaves the form open, with nothing set. Android 6 to 8 shows no biometric unlock switch, since the secure storage there releases the key without a check. With biometric unlock on, Use biometrics works on the unlock screen and in the access re-check, and cancelling it changes nothing. Turning biometric unlock off asks for the passphrase. On Android, after adding a fingerprint in the system settings, Use biometrics says biometric unlock was turned off, and turning it on again works.
- Password managers and autofill don't offer to fill or save any passphrase or password, and Done or Enter in the first-run form only closes the keyboard.
- Screen capture: screenshots are blocked on Android, and the window is missing from screenshots and screen sharing on Windows and macOS. On iOS and Android, the app switcher shows a cover.
- Clipboard: a copied code is gone from the clipboard after 30 seconds. It is missing from Windows clipboard history (Win+V) and from the Android clipboard preview, and on iOS it doesn't reach a Mac through Universal Clipboard.
- Storage: on a desktop build, damage `vaults.json` and `vaults.copy.json` in the app's data folder; the app offers to set them aside, and a restore from a backup brings the vaults back.
- On desktop, the window opens centered at 1200 by 800 and can't shrink below 380 by 600. The launch screen uses the theme's background color.
- The system file picker: cancel, save, and choosing a file.

Once a release is out, also check that each new signed build opens the vaults the previous one saved.
