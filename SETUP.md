# Platform setup

## Android

Use the Android toolchain reported by `flutter doctor -v`. For a signed release, create the ignored `android/key.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. The keystore path is absolute or relative to `android/app`. Build with `flutter build appbundle --release`.

For CI signing, set `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` in the repository secrets. Builds without an upload keystore are unsigned.

Android cloud backup and device transfer are turned off for all app data. Move vaults to a new device with the app's own encrypted backups, then turn on biometric unlock again there.

The `INTERNET` permission serves only the time check against cloudflare.com, which runs when the system has no network time (always before Android 13).

## Apple platforms

Set your development team and signing identities in Xcode for distribution. Check camera access, Face ID on iOS and Keychain access on the signed app. The macOS sandbox grants access to files the user selects, and the network client entitlement allows only the time check against cloudflare.com. Configure iOS provisioning and macOS notarization for your distribution channel.

## Web

Prepare the files the repository doesn't hold, then build:

```sh
node tool/prepare_web.mjs
dart compile js -O2 tool/vault_kdf_worker.dart -o web/vault-kdf.js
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

## Release smoke checks

The packaging workflow stages candidate artifacts as a draft. Before publication, sign Android and iOS with the `dev.bitanon.authenticator` app identifier, sign and notarize the macOS app, and Authenticode-sign the Windows executable and installer. Verify the signatures on the artifacts that will actually be distributed, then replace the unsigned candidates in the draft.

Install the packaged build on each shipping target and check:

- First run: create a vault, and restore from a backup made on another platform.
- Vault switching, locking, auto-lock and the lock button's countdown.
- Manual setup, and copying a live code.
- Network time: with the device clock set 3 minutes off and automatic time turned off, a code still matches another authenticator after the app starts or returns.
- Camera permission and scanning, and reading a QR code from an image (Android, iOS and macOS).
- Biometric enrollment and unlock (Android, iOS and macOS). Creating a vault with biometric unlock on and cancelling the check leaves the form open, with no vault created. Android 6 to 8 shows no biometric unlock switch, since the secure storage there releases the key without a check. With biometric unlock on, Use biometrics works in Delete vault, Change passphrase, Move or copy, the access re-check and a restore, and cancelling it changes nothing. Turning biometric unlock off asks for the passphrase.
- Password managers and autofill don't offer to fill or save any passphrase or password, and Done or Enter in the Create vault form only closes the keyboard.
- Screen capture: screenshots are blocked on Android, and the window is missing from screenshots and screen sharing on Windows and macOS. On iOS and Android, the app switcher shows a cover.
- On desktop, the window opens centered at 1200 by 800 and can't shrink below 380 by 600. The launch screen uses the theme's background color.
- The system file picker: cancel, save, and choosing a file.

Once a release is out, also check that each new signed build opens the vaults the previous one saved.
