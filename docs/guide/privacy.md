# Privacy policy

Bitanon Authenticator keeps your accounts on your device. It has no accounts, no ads, no analytics and no tracking, and Bitanon never receives your vaults, your codes or anything about how you use the app.

This policy covers the app on Android, iOS, macOS, Windows, Linux and the web, and the website it is published on. It takes effect on 10 December 2026.

## What the app stores

- **Vaults.** Your vaults, with their names and accounts, are saved on your device, encrypted under your passphrase with Argon2id and AES-256-GCM. Bitanon can't read them, and a lost passphrase can't be recovered.
- **Unencrypted details.** Your settings, whether biometric unlock is on, the count of recent wrong passphrases and when you last backed up or dismissed the backup reminder are stored unencrypted on your device, so the app can apply them and keep the wait between tries while it is locked.
- **Biometric unlock.** When you turn it on, the app's key is kept in the system keystore or keychain, which releases it only after your fingerprint or face is checked. The app never sees your biometric data; the system checks it.
- **Backups.** A backup is an encrypted file saved where you choose. It leaves your device only if you move it.
- **On the web,** vaults are saved in the browser's storage for the page's address. Clearing the site's data removes them.

Android's cloud backup and device transfer are turned off for the app. Elsewhere, the system's own backups can copy the app's data folder: Time Machine on macOS, a roaming profile on Windows, iCloud or a computer backup on iOS, or a backup of your home folder on Linux. Those copies hold your vaults still encrypted, along with the unencrypted details above, and Bitanon receives none of them.

## What the app sends

The app makes one kind of request: a time check, so codes stay right when the device clock is off.

- On Android 13 and later, the app uses the network time the system already has, and sends nothing.
- On the web, it reads the time from the server the page came from.
- Elsewhere, including Android 12 and earlier and Android when the system has no network time yet, it asks cloudflare.com for the time over HTTPS when the app starts, then at most once an hour while it runs.

The request carries nothing from your vaults, and the app sets no cookies. Cloudflare, or the server hosting the web app, sees your device's IP address, as with any request. See the [Cloudflare privacy policy](https://www.cloudflare.com/privacypolicy/).

The app sends nothing else. It has no crash reporting and no usage statistics. On Android, the QR scanner reads codes on the device with Google's ML Kit, and the app leaves out the service ML Kit would use to report usage to Google.

## Permissions

- **Camera,** to scan setup QR codes. Frames are read on the device and never saved or sent.
- **Photos and files,** only the image or file you choose, to read a QR code, import accounts or restore a backup.
- **Biometrics,** only when you turn on biometric unlock.

## Clipboard

When you copy a code or a setup key, the app removes it from the clipboard after 30 seconds, and asks the system and clipboard managers to keep it out of clipboard history and preview where the platform allows.

## This website

This policy is published on bitanon.dev, which also hosts the app's guide. The website uses Cloudflare Web Analytics to count visits to its pages; the app never loads it. Your browser loads a script from Cloudflare that reports the page's address, the page you came from, your browser and device type, and how fast the page loaded. It sets no cookies and stores nothing in your browser, and Bitanon sees only totals, such as visits for each page and country. Cloudflare sees your IP address, as with any request. See the [Cloudflare privacy policy](https://www.cloudflare.com/privacypolicy/).

## Keeping and deleting data

Bitanon receives nothing, so it keeps nothing about you. Your data stays on your device until you remove it: with **Delete forever** in the app, by clearing the app's data or uninstalling it, or on the web by clearing the site's data. On Windows, macOS and Linux, removing the app leaves its data folder behind, so delete that folder too. Backup files are yours to keep or delete.

## Children

The app collects nothing from anyone, children included.

## Changes

If this policy changes, the new version appears on this page with its date, and the app's source history keeps every earlier version.

## Contact

Ask about privacy or this policy at [support@bitanon.dev](mailto:support@bitanon.dev). Report a problem at [github.com/bitanon/authenticator/issues](https://github.com/bitanon/authenticator/issues), and a security issue privately, as the [security policy](https://github.com/bitanon/authenticator/security/policy) describes.
