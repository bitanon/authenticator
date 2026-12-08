# Platform setup

## Android

Use the Android toolchain reported by `flutter doctor -v`. For a signed release, create the ignored `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`. The keystore path is absolute or relative to `android/app`. Keep the keystore and passwords outside version control. Build with `flutter build appbundle --release`.

## Apple platforms

Set your development team and signing identities in Xcode. The app needs camera access for QR scanning and Face ID permission for biometric unlock on iOS. The macOS sandbox includes access to files selected by the user. Verify Keychain access for the signed application on each target.

## Web and desktop

Run `flutter build web --release` for a web distribution. Serve over HTTPS for camera access. The browser stores the encrypted vault in site storage. Clearing site data removes the local vault. Save an encrypted backup before clearing it.

For Windows builds, install the matching x64/x86 C++ ATL component in Visual Studio Build Tools and enable the nuget.org package source for the native plugins. Use the target platform?s Flutter desktop toolchain for native builds. Test the system file picker on each shipping platform, including cancel, overwrite, and restoring a file created on another device.
