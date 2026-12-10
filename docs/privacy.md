# Privacy policy

Bitanon Authenticator keeps your accounts on your device. It has no accounts, no ads, no analytics and no tracking, and Bitanon never receives your vaults, your codes or anything about how you use the app.

This policy covers the app on Android, iOS, macOS, Windows, Linux and the web. It takes effect on 10 December 2026.

## What the app stores

- **Vaults.** Your accounts, setup keys and settings are saved on your device, each vault encrypted under its own passphrase with Argon2id and AES-256-GCM. Bitanon can't read them, and a lost passphrase can't be recovered.
- **Unencrypted details.** Vault names and colors, the times a vault was changed, backed up or archived, and the count of recent wrong passphrases are stored unencrypted on your device, so the app can show them and keep the wait between tries while the vaults are locked.
- **Biometric unlock.** When you turn it on for a vault, the vault's key is kept in the system keystore or keychain, which releases it only after your fingerprint or face is checked. The app never sees your biometric data; the system checks it.
- **Backups.** A backup is an encrypted file saved where you choose. It leaves your device only if you move it.
- **On the web,** vaults are saved in the browser's storage for the page's address. Clearing the site's data removes them.

Android's cloud backup and device transfer are turned off for the app, so your vaults are not copied to a cloud account.

## What the app sends

The app makes one kind of request: a time check, so codes stay right when the device clock is off.

- On Android 13 and later, the app uses the network time the system already has, and sends nothing.
- On the web, it reads the time from the server the page came from.
- Elsewhere, and on Android when the system has no network time, it asks cloudflare.com for the time over HTTPS, at most once an hour.

The request carries no cookies and nothing from your vaults. Cloudflare, or the server hosting the web app, sees your device's IP address, as with any request. See the [Cloudflare privacy policy](https://www.cloudflare.com/privacypolicy/).

The app sends nothing else. It has no crash reporting and no usage statistics.

## Permissions

- **Camera,** to scan setup QR codes. Frames are read on the device and never saved or sent.
- **Photos and files,** only the image or file you choose, to read a QR code, import accounts or restore a backup.
- **Biometrics,** only for the vaults where you turn biometric unlock on.

## Clipboard

When you copy a code or a setup key, the app removes it from the clipboard after 30 seconds, and asks the system and clipboard managers to keep it out of clipboard history and preview where the platform allows.

## Children

The app collects nothing from anyone, children included.

## Changes

If this policy changes, the new version appears on this page with its date, and the app's source history keeps every earlier version.

## Contact

Report a problem or ask a question at [github.com/bitanon/authenticator/issues](https://github.com/bitanon/authenticator/issues).
