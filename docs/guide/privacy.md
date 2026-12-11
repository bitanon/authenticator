# Privacy policy

Bitanon Authenticator keeps your accounts on your device. It has no accounts, no ads, no analytics and no tracking. Bitanon, which makes the app, never receives your vaults, your codes or anything about how you use the app, and it sells and shares no data.

This policy covers Bitanon Authenticator on Android, iOS, macOS, Windows, Linux and the web. It takes effect on 11 December 2026.

## What the app stores

- **Vaults.** Your vaults, with their names and accounts, are saved on your device, encrypted under your passphrase with Argon2id and AES-256-GCM. Bitanon can't read them, and a lost passphrase can't be recovered.
- **Unencrypted details.** Your settings, whether biometric unlock is on, the count of recent wrong passphrases and when you last backed up or dismissed the backup reminder are stored unencrypted on your device, so the app can apply them and keep the wait between tries while it is locked.
- **Biometric unlock.** When you turn it on, the app's key is kept in the system keystore or keychain, which releases it only after your fingerprint or face is checked. The app never sees your biometric data; the system checks it.
- **Backups.** A backup is an encrypted file saved where you choose. It leaves your device only if you save it to a cloud folder or move it, and Bitanon never receives it.
- **On the web,** vaults are saved in the browser's storage for the page's address. Clearing the site's data removes them.

Android's cloud backup and device transfer are turned off for the app. Elsewhere, the system's own backups can copy the app's data folder: Time Machine on macOS, a roaming profile on Windows, iCloud or a computer backup on iOS, or a backup of your home folder on Linux. Those copies hold your vaults still encrypted, along with the unencrypted details above, and Bitanon receives none of them.

## What the app sends

The app makes one kind of request: a time check, so codes stay right when the device clock is off.

- On Android 13 and later, the app uses the network time the system already has, and sends nothing.
- On the web, it reads the time from the server the page came from.
- Elsewhere, including Android 12 and earlier and Android when the system has no network time yet, it asks cloudflare.com for the time over HTTPS when the app starts, then at most once an hour while it runs.

The request carries nothing from your vaults, and the app sets no cookies. Cloudflare, or the server hosting the web app, sees your device's IP address, as with any request; Bitanon doesn't. See the [Cloudflare privacy policy](https://www.cloudflare.com/privacypolicy/).

The app sends nothing else. It has no crash reporting, no usage statistics and no advertising ID. On Android, the QR scanner reads codes on the device with Google's ML Kit. ML Kit is built to send Google usage statistics, such as the device model, the app's version and an ID for the install; the app leaves out the service ML Kit would send them through, so nothing is sent.

## What leaves the app

Bitanon receives nothing from the app, so it has nothing to share or sell, and no other company receives your data through the app. Your accounts leave the app only when you choose:

- **Backups** go where you save them. A cloud folder you pick keeps its copy, still encrypted, under that service's own terms.
- **Export** shows the accounts you choose as QR codes on the screen, for another app to scan. Anyone who sees those codes can add the accounts.
- **Copy** puts a code or setup key on the clipboard, as [Clipboard](#clipboard) describes.

## How your data is protected

- Your vaults and backups are encrypted under a key made from your passphrase. The key stays in memory only while the app is unlocked, and locking overwrites it.
- The app locks after 30 seconds to 5 minutes without input, as you set, and can lock as soon as you leave it.
- Showing or copying a setup key and exporting accounts ask you to confirm it's you, with biometrics or your passphrase, unless you did in the last minute.
- Android blocks screenshots and screen recording, Windows and macOS keep the window out of them, and iOS and Android cover the app in the app switcher.
- The time check uses HTTPS, so nobody on the network can read or change it.

The [security guide](security.md) explains each of these.

## Permissions

- **Camera,** to scan setup QR codes. Frames are read on the device and never saved or sent.
- **Photos and files,** only the image or file you pick in the system's picker, to read a QR code, import accounts or restore a backup. The app can't see your other photos or files, and it deletes the copy the picker leaves in its cache once the file is read.
- **Biometrics,** only when you turn on biometric unlock. Android also lists fingerprint, its older name for the same check.
- **Network access,** only for the time check. Android also lists network state, which Google's libraries use to tell whether the device is online.

The app asks for no other permission: no location, contacts, microphone, notifications or access to your storage.

## Clipboard

When you copy a code or a setup key, the app removes it from the clipboard after 30 seconds, and asks the system and clipboard managers to keep it out of clipboard history and preview where the platform allows. Before removing it, the app may read the clipboard once to check that it still holds that copy, so anything you copied since stays. It reads the clipboard at no other time.

## Keeping and deleting data

Bitanon receives nothing from the app, so it keeps nothing about you and has nothing to delete on request. Your data stays on your device until you remove it: with **Delete forever** in the app, by clearing the app's data or uninstalling it, or on the web by clearing the site's data. On Windows, macOS and Linux, removing the app leaves its data folder behind, so delete that folder too. Backup files are yours to keep or delete.

## Children

The app collects nothing from anyone, children included.

## Changes

If this policy changes, the new version appears on this page with its date, and the app's source history keeps every earlier version.

## Contact

Bitanon Authenticator is made by Bitanon. Ask about privacy or this policy at [support@bitanon.dev](mailto:support@bitanon.dev). Report a problem at [github.com/bitanon/authenticator/issues](https://github.com/bitanon/authenticator/issues), and a security issue privately, as the [security policy](https://github.com/bitanon/authenticator/security/policy) describes.
