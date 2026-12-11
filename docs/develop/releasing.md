# Releasing

How a release is cut and checked before it is published. Work through the steps in order. [Building](building.md) covers the workflows, the packages and the signing secrets.

## Before the first release only

- The repository is public, so the **Source code** and **Report a problem** links in **About** work and build provenance attestations are free.
- The privacy page from `docs/guide/privacy.md` is live at https://bitanon.dev/authenticator/privacy.
- Private vulnerability reporting is on in the repository settings, as [the security policy](../../SECURITY.md) promises.
- From then on, any change to a stored format bumps its version and adds a migration with tests ([formats](formats.md#versions-and-migrations)).

## Steps

1. **Bump.** Choose the version, then run `dart run tool/bump_version.dart patch|minor|major|1.2.3`. It changes `pubspec.yaml` only and raises the build number.
2. **Check.** The guide and these develop docs describe what ships, and `dart run tool/verify.dart` passes.
3. **Commit** as "Release 1.2.3", with no attribution lines.
4. **Tag** `v1.2.3` on that commit, and push the commit and the tag. Build packages runs; follow it with `gh run watch`. Its release job stops when the tag doesn't match `pubspec.yaml`.
5. **Draft.** The release job stages every package as a GitHub release draft, with `SHA256SUMS` and a build provenance attestation for every package. Signing ran only for the platforms whose secrets are set: list the packages left unsigned.
6. **Sign and verify.** CI always signs Android, since a tag fails without its key, and signs macOS and Windows when their secrets are set. Without them, macOS is signed ad hoc and Windows is unsigned: say so in the release notes and link to [installing](../guide/platforms.md#installing). To sign a package by hand, replace them in the draft and update their lines in `SHA256SUMS`. A file signed by hand has a new digest that no attestation covers, so say so in the release notes. Verify the signatures on the files that will be distributed, check each against `SHA256SUMS` (`sha256sum -c SHA256SUMS`), and check each file CI built and nobody changed with `gh attestation verify <file> -R bitanon/authenticator`.
7. **Smoke check** each shipping target, below, and list the checks still to do on devices you can't reach.
8. **Publish** the draft: `gh release edit v1.2.3 --draft=false`. Update site runs and rebuilds bitanon.dev, which then offers the new downloads.

**Why checksums and attestations:** anyone can check that a download matches `SHA256SUMS`, and that a package CI built came from this repository's workflow. Attestations need a public repository, or GitHub Enterprise Cloud for a private one.

## Smoke checks

Install the packaged build on each shipping target and check:

- **About** shows the version being released.
- First run: set the passphrase, and on another install restore from a backup made on another platform, which then opens with the backup's passphrase.
- Vault switching without a prompt, locking, auto-lock and the lock button's countdown.
- **Enter a setup key**, **Paste a setup link** with an `otpauth://` and an `otpauth-migration://` link, and copying a live code.
- Network time: with the device clock set 3 minutes off and automatic time turned off, a code still matches another authenticator after the app starts or returns. Turning automatic time back on while the app is open keeps the codes right.
- Camera permission and scanning (Android, iOS, macOS and the web), and reading a QR code from an image with **Choose a QR code image** and on the scan page (Android, iOS and macOS).
- On Windows, text uses Segoe UI and codes Geist Mono.
- Android sends nothing to Google: with a network capture running (for example a capture proxy or the emulator's `-tcpdump` option), launch, scan with the camera and from an image, and leave the app open for a few minutes. The only request is to cloudflare.com, and none on Android 13 and later with network time.
- The macOS build signed ad hoc opens after **Open Anyway** and shows no biometric unlock switch. The Windows ZIP and installer start on a PC without the Visual C++ redistributable, such as a fresh Windows Sandbox.
- On Linux, the Debian package installs on Ubuntu 24.04, and the running window shows the app's icon in the dock.
- Biometric enrollment and unlock (Android, iOS and macOS):
  - Setting the passphrase with biometric unlock on and cancelling the check leaves the form open, with nothing set.
  - Android 7 and 8 show no biometric unlock switch, since the secure storage there releases the key without a check.
  - With biometric unlock on, the unlock screen waits for **Use biometrics**, also after a lock. It works there and in the access re-check, and cancelling it with its Cancel button, Back or a tap outside changes nothing and leaves **Unlock** and **Use biometrics** working.
  - Turning biometric unlock off asks for the passphrase.
  - On Android, after adding a fingerprint in the system settings, **Use biometrics** says biometric unlock was turned off, and turning it on again works.
- Password managers and autofill don't offer to fill or save any passphrase or password, and Done or Enter in the first-run form only closes the keyboard.
- Screen capture: screenshots are blocked on Android, and the window is missing from screenshots and screen sharing on Windows and macOS. On iOS and Android, the app switcher shows a cover.
- Clipboard: a copied code is gone from the clipboard after 30 seconds. It is missing from Windows clipboard history (Win+V) and from the Android clipboard preview, and on iOS and macOS it doesn't reach another Apple device through Universal Clipboard.
- Storage: on a desktop build, damage `vaults.json` and `vaults.copy.json` in the app's data folder. The app offers **Set aside and start over**, and a restore from a backup brings the vaults back. With `"version": 2` in both files instead, the app asks for an update and leaves the files alone.
- On desktop, the window opens centered at 1200 by 800 and can't shrink below 380 by 600. The launch screen uses the theme's background color.
- The system file picker: cancel, save, and choosing a file.

Once a release is out, also check that each new signed build opens the vaults the previous one saved.
