# Building

How to set up, check and build Bitanon Authenticator on each platform, what CI runs and how packages are signed. [Releasing](releasing.md) covers cutting a release.

## Toolchain

Use Flutter 3.50 or later with Dart 3.14 or later.

```sh
flutter pub get
flutter run
dart run tool/verify.dart
```

CI pins Flutter 3.50.2 in `.github/actions/setup-flutter` and installs packages with `flutter pub get --enforce-lockfile`, so commit `pubspec.lock` with any package change. Add no package without a strong reason.

## Checks

`dart run tool/verify.dart` runs these checks in order and stops at the first failure:

1. `flutter pub get`
2. the format check on `lib`, `test` and `tool` (`--fix` formats instead)
3. `flutter analyze`
4. the consistency guard, `dart run tool/check_consistency.dart`
5. `flutter test`

CI runs the same checks, plus the package advisory check and the web build.

Turn on the pre-commit hook once with `git config core.hooksPath .githooks`. Before each commit it runs the format check, the analyzer and the guard. The tests run only in `verify.dart` and CI.

The consistency guard checks what the analyzer can't:
- no `Icons.` outside `shared/app_icons.dart`;
- no raw colors outside `shared/theme/` and `models/account_colors.dart`;
- no raw durations in UI code: `lib/app/`, `lib/screens/` and `lib/shared/` apart from `shared/theme/`;
- no raw sizes in `EdgeInsets` or `BorderRadius.circular` outside `shared/theme/` and `shared/layout.dart`;
- no Dart file in `lib`, `test` or `tool` over 300 lines;
- no em dash, en dash, zero-width character, byte order mark or non-breaking space in any tracked file or in `.claude/skills`.

**Why:** rules that live only in a document drift. The folder import rules in [architecture](architecture.md#import-rules) are the exception: reviews keep them.

## The version

The version lives only in `pubspec.yaml`. Change it with:

```sh
dart run tool/bump_version.dart patch    # or minor, major, build, or 1.2.3
```

It edits `pubspec.yaml` and raises the build number by one, since the stores refuse a build number twice. `flutter run` and `flutter build` compile the pubspec version, or `--build-name`, into the app as `appBuildName` from `package:flutter/services.dart`. **About** shows it, and leaves the version out when it is null.

**Why:** one place for the version, so **About** can't disagree with the package. The release job also checks the tag against `pubspec.yaml`.

## Android

- Use the Android toolchain `flutter doctor -v` reports.
- For a signed release, create the ignored `android/key.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. The keystore path is absolute or relative to `android/app`. Build with `flutter build appbundle --release`.
- Android cloud backup and device transfer are off for all app data. **Why:** vaults move between devices only in the app's own encrypted backups. After a move, turn on biometric unlock again on the new device.
- The `INTERNET` permission serves only the time check against cloudflare.com, which runs when the system has no network time (always before Android 13).
- The scanner bundles Google ML Kit, which reads codes on the device but would report usage to Google. The manifest removes the backend it reports through (`TransportBackendDiscovery`), so nothing is sent. **Why:** the privacy policy promises no request besides the time check. Check the release's merged manifest after updating `mobile_scanner`.

## Apple platforms

- For local signed builds, set your development team and signing identities in Xcode. Check camera access, Face ID on iOS and Keychain access on the signed app.
- The macOS sandbox grants access to the files the user selects. The network client entitlement allows any outgoing connection, but the app uses it only for the time check against cloudflare.com.
- Both apps carry a privacy manifest (`PrivacyInfo.xcprivacy`) that declares no tracking and no collected data.
- Biometric unlock on macOS keeps its key in the data protection keychain. If the signed app can't save a key, add a Developer ID provisioning profile that includes the keychain access group.
- That keychain refuses an app signed without a team. Without a Developer ID, CI removes the `keychain-access-groups` entitlement and builds with `--dart-define=MACOS_KEYCHAIN=false`, which hides biometric unlock, and Xcode signs the app ad hoc. **Why:** an app that offers biometric unlock and then can't save the key is worse than one that doesn't offer it.

## Web

Prepare the files the repository doesn't hold, then build:

```sh
node tool/prepare_web.mjs
dart compile js -O2 tool/kdf_worker.dart -o web/kdf-worker.js
flutter build web --release --no-web-resources-cdn
```

- `tool/prepare_web.mjs` downloads the pinned ZXing scanner (`web/zxing.js`) and the fallback fonts the Flutter web engine uses for scripts and emoji that Geist doesn't cover, about 35 MiB in 728 files. Each file is checked against a pinned hash, the fonts against `tool/web_fonts.lock`. Browsers download only the fonts a page needs.
- After a Flutter upgrade changes the engine's font list, the script stops and asks you to run `node tool/prepare_web.mjs --update-fonts`, which records the new fonts' hashes. Review that change like any other dependency update.
- `web/kdf-worker.js` runs key derivation off the page's thread. It is built from `tool/kdf_worker.dart` and `utils/kdf/key_derivation.dart`, and is not committed. Rebuild it after any change to the key derivation ([formats](formats.md#key-derivation)).
- The content security policy in `web/index.html` allows only the app's own origin. It needs `blob:` in `connect-src` for the file picker to read files.
- `web/no-autofill.js` asks browser extensions to skip every field.

**Why the build serves everything itself:** with CanvasKit, the scanner and the fonts on the app's own origin, the page loads nothing from other sites and no font request reaches Google. The fonts add about 35 MiB to the package, but each browser fetches only what it needs.

### Check in a browser

Check the web build after any change to `web/`, the content security policy, the fonts, the key worker or anything else the build loads, and before a release:

1. Serve `build/web` over HTTP on localhost, for example `npx http-server build/web -p 8080 -c-1`, and open it in Chrome with a fresh profile, since the app keeps its vaults in the site's storage.
2. From start to unlock, the console shows no content security policy violation and no request to another origin.
3. Set a passphrase and unlock. Argon2id runs in `kdf-worker.js`, and the page stays responsive meanwhile.
4. Import the encrypted Aegis and 2FAS samples from `test/fixtures/import/`. Their key derivation runs in the worker too.
5. The scanner opens, with `zxing.js` from the same origin, and reading a QR code from an image works.
6. With the network blocked in the developer tools, account names in Chinese, Japanese and emoji still render.
7. Resize to 400, 900 and 1400 px: one page, then two panes, then the rail with two panes.
8. Reload: the vaults and settings such as the theme stay.

### Hosting

Serve `build/web` on its own HTTPS origin. A policy in the page can't stop other sites from framing it, so send these headers from the server:

```
Content-Security-Policy: frame-ancestors 'none'
X-Content-Type-Options: nosniff
Referrer-Policy: no-referrer
Permissions-Policy: camera=(self), microphone=(), geolocation=()
Cross-Origin-Opener-Policy: same-origin
Strict-Transport-Security: max-age=31536000
```

Serve `.wasm` files as `application/wasm`. The app corrects its clock from the `Date` header of its own origin, so keep the server's clock synced and don't strip that header.

## Fonts

Geist and Geist Mono are bundled in `assets/fonts/` under the SIL Open Font License (`assets/fonts/OFL.txt`), which `main.dart` adds to the licenses page. The web's fallback fonts come from `prepare_web.mjs`, above.

## Windows

Install **C++ ATL for the x64/x86 build tools** for your MSVC version in Visual Studio Installer. The secure storage plugin needs the `atlstr.h` header from that component. Enable the nuget.org package source for native plugins, then run `flutter build windows --release`. CI builds the installer with Inno Setup from `windows/installer.iss`.

- The build copies the Visual C++ runtime DLLs next to `authenticator.exe` (`InstallRequiredSystemLibraries` in `windows/CMakeLists.txt`), so the app starts on a PC without the redistributable. CI checks they are there before packaging.
- `CompanyName` and `ProductName` in `windows/runner/Runner.rc` name the data folder, `%APPDATA%\Bitanon\Authenticator`. Changing either after a release moves the vaults, so it needs a migration.

## Linux

Install the [Flutter Linux toolchain](https://docs.flutter.dev/platform-integration/linux/setup) and the native plugin dependencies the [package workflow](../../.github/workflows/build-packages.yml) installs. Run `flutter build linux --release` to produce the executable bundle. CI passes the bundle to [the Debian packaging script](../../packaging/linux/build-deb.sh).

- CI builds on a fixed image, `ubuntu-24.04`. The packages need glibc 2.38 or later, and the script reads the floor from the binaries into the package's `libc6` dependency. **Why:** a newer image would raise the floor without any change here.
- The desktop file is named after the app's ID, `dev.bitanon.authenticator.desktop`, with a matching `StartupWMClass`, so desktops match the window to its launcher.

Linux and Windows unlock with the passphrase only and need no keyring.

## CI

| Workflow | Runs | Does |
| --- | --- | --- |
| **Test** | On pushes and pull requests, except those that change only Markdown, `docs/` or `.claude/`; by hand; and from Build packages | Checks the locked packages for advisories, formatting, analysis and the guard, runs the tests on Linux, Windows and macOS, and builds the web app |
| **Check docs** | On pushes and pull requests that change Markdown, `docs/` or `.claude/` | Runs the guard, for the plain-text rules |
| **Build packages** | By hand, or from a version tag such as `v1.0.0` | Runs Test, builds every platform with the pinned SDK and lockfile, and signs each platform whose secrets are set. From a tag, it stages a release draft with `SHA256SUMS` and build provenance |
| **Update site** | When a release draft is published | Starts a bitanon.dev build, so the site shows the new version within minutes. Needs the `SITE_DISPATCH_TOKEN` organization secret; without it, it only warns and the site catches up on its own schedule |

Dependabot opens weekly pull requests for the pinned actions and the pub packages. Read each package's changelog and the `flutter pub outdated` advisories before merging.

## Packages

| Platform | Packages |
| --- | --- |
| Android | `Authenticator-Android-armv7.apk`, `-arm64.apk` and `-x86_64.apk` |
| macOS | `Authenticator-macOS.zip` and `.dmg`, universal for Intel and Apple silicon |
| Windows | `Authenticator-Windows-Setup-x64.exe` and the portable `Authenticator-Windows-x64.zip` |
| Linux | `Authenticator-Linux-amd64.deb` and the portable `.tar.gz` |
| Web | `Authenticator-Web.zip`, the static site |

The release job gives the packages these names, without the build number, so links to the latest release keep working. CI also builds an Android App Bundle and the iOS app, which stay out of the GitHub release: iOS ships through TestFlight and the App Store, and the App Bundle only goes to Google Play.

On macOS, open the DMG and drag Authenticator into Applications. On Debian or Ubuntu, install the package with `sudo apt install ./Authenticator-Linux-amd64.deb`.

## Signing

Build packages signs each platform whose repository secrets are set and leaves the others unsigned. **Why:** the workflow works before every signing account is in place. Store files as base64 (`base64 -i file`, or `[Convert]::ToBase64String([IO.File]::ReadAllBytes('file'))` in PowerShell).

| Platform | Secrets | Result |
| --- | --- | --- |
| Android | `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Signed APKs and App Bundle. A tag build fails without them |
| iOS | `APPLE_TEAM_ID`, `IOS_DISTRIBUTION_CERTIFICATE_BASE64` and `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD` (an Apple Distribution `.p12`), `IOS_PROVISIONING_PROFILE_BASE64` (an App Store profile for `dev.bitanon.authenticator`) | A signed IPA. With the App Store Connect key below, tag builds also go to TestFlight |
| macOS | `APPLE_TEAM_ID`, `MACOS_DEVELOPER_ID_CERTIFICATE_BASE64` and `MACOS_DEVELOPER_ID_CERTIFICATE_PASSWORD` (a Developer ID Application `.p12`), optionally `MACOS_PROVISIONING_PROFILE_BASE64` (a Developer ID profile) | An app signed with the hardened runtime, in both the ZIP and the DMG. With the App Store Connect key, the app is notarized and stapled, and the DMG is signed, notarized and stapled too |
| Apple, shared | `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_BASE64` (the `.p8` file of an API key with the App Manager role) | TestFlight uploads and notarization |
| Windows | `WINDOWS_CERTIFICATE_BASE64` and `WINDOWS_CERTIFICATE_PASSWORD` (a code signing `.pfx`) | The app, its DLLs and the installer signed with SHA-256 and a timestamp |

Public code signing certificates for Windows now come with keys held in hardware or a cloud service, which a `.pfx` can't hold. With such a certificate, replace the two signtool steps with the provider's signing tool; the rest of the job stays.

Without its secrets, macOS is signed ad hoc and Windows is left unsigned, and [installing](../guide/platforms.md#installing) tells users how to open them.

**The Android key is permanent.** Android installs an update only when it is signed with the same key, and uninstalling erases the vaults, so every release is signed with the one key in the secrets. Make it once, for example with `keytool -genkeypair -v -keystore authenticator-release.jks -keyalg RSA -keysize 4096 -validity 36500 -alias authenticator`, choosing its passwords yourself, and keep the keystore and its passwords backed up offline: a secret can't be read back. If the app later goes to Google Play, upload this key as the app signing key when enrolling, and give the App Bundle version codes above the split APKs' (1000 times the ABI number plus the build number), so either channel can update the other.
