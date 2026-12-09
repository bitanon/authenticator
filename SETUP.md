# Platform setup

## Android

Use the Android toolchain reported by `flutter doctor -v`. For a signed release, create the ignored `android/key.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. The keystore path is absolute or relative to `android/app`. Build with `flutter build appbundle --release`.

For CI signing, set `ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` in the repository secrets. Builds without an upload keystore are unsigned.

Android cloud backup and device transfer are turned off for all app data. Move vaults to a new device with the app's own encrypted backups, then enable biometric unlock again there.

## Apple platforms

Set your development team and signing identities in Xcode for distribution. Check camera access, Face ID on iOS and Keychain access on the signed app. The macOS sandbox grants access to files the user selects. Configure iOS provisioning and macOS notarization for your distribution channel.

## Web

Prepare local scanner and worker assets with `node tool/prepare_web.mjs` and `dart compile js -O2 tool/vault_kdf_worker.dart -o web/vault-kdf.js`. Run `flutter build web --release --no-web-resources-cdn`. Serve `build/web` on a dedicated HTTPS origin, separate from any earlier PIN-based release. The page uses a same-origin content security policy.

## Windows

Install **C++ ATL for the x64/x86 build tools** for your MSVC version in Visual Studio Installer. The secure storage plugin needs the `atlstr.h` header from that component. Enable the nuget.org package source for native plugins, then run `flutter build windows --release`.

## Linux

Install the [Flutter Linux toolchain](https://docs.flutter.dev/platform-integration/linux/setup) and the native plugin dependencies listed in the [package workflow](.github/workflows/build-packages.yml). Run `flutter build linux --release` to produce the executable bundle. The workflow passes this bundle to [the Debian packaging script](packaging/linux/build-deb.sh). Linux and Windows unlock with the passphrase only and need no keyring.

## Release smoke checks

The packaging workflow stages candidate artifacts as a draft. Before publication, sign Android and iOS with the `dev.bitanon.authenticator.v2` app identifier, sign and notarize the macOS app, and Authenticode-sign the Windows executable and installer. Verify the signatures on the artifacts that will actually be distributed, then replace the unsigned candidates in the draft. The v2 package identities install alongside any earlier PIN-based release, which this version does not read.

Install the packaged build on each shipping target. Check first-run restore, vault switching and locking, manual setup, and copying a live code. On supported devices, check camera permissions and biometric enrollment and unlock. Confirm the system file picker supports cancel, save, and restoring a file from another platform. Verify that a signed upgrade from the previous v2 build can still open existing vaults.
