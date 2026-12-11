# Security

How Bitanon keeps your accounts safe on the device. [Backup and restore](backup-restore.md) covers backup files, and the [privacy policy](privacy.md) covers what the app stores and sends. For how the code does each of these, with diagrams and the limits of the design, see [vault security](../develop/vault-security.md).

## Encryption

- **Sealed vaults.** Every vault is sealed with AES-256-GCM under a key derived from your passphrase with Argon2id (64 MiB of memory, 3 passes).
- **Names too.** Vault names, colors and dates are sealed with the accounts. Why: the locked app shows nothing about your vaults, not even how many there are.
- **One passphrase.** Every vault is sealed in one envelope under one key, so the passphrase opens them all. Why: one secret to remember, and accounts move between vaults and restore without a prompt. A vault that someone else can open without opening the rest isn't supported.
- **No swapping.** The sealed data is marked as the app's own or as a backup, so neither opens as the other.
- **One save at a time.** All vaults are saved together as one revision, so an interrupted save never leaves half a change.
- **No recovery.** Bitanon has no copy of your passphrase and no reset. A lost passphrase can't be recovered.

## What is stored unencrypted

Only these, beside the sealed vaults:

- the settings: theme, **Auto-lock**, **Lock when leaving the app** and **Backup reminder**;
- whether biometric unlock is on;
- the count of recent wrong passphrases and when the wait ends;
- when the last backup was saved, and when its reminder was dismissed.

Why: the locked app keeps its theme and auto-lock, and the wrong-passphrase wait works without the passphrase. The backup times sit outside the vaults so that recording a backup saves a small change instead of sealing every vault again, and a backup still counts when the app locked while its file was being saved. They say when, never what.

## Wrong passphrases

- Each wrong passphrase makes the app wait before the next try: 1 second, then twice as long each time, up to 32 seconds. No passphrase is checked during the wait, not even the right one. Once it is over, the right passphrase resets the count, so a later wrong one waits 1 second again.
- Every passphrase prompt waits the same: unlocking, the access re-check, turning biometric unlock off and **Change passphrase**.
- The wait is saved, so leaving the screen or restarting the app doesn't reset it. A device clock set back can't stretch it past 32 seconds.
- Opening a backup saved under an older passphrase checks the file, not the app, so a wrong guess there adds no wait.

Why so short: Argon2id already makes each guess slow. The wait stops fast guessing without locking you out in normal use.

## Locking

- **Auto-lock** locks the app after 30 seconds, 1, 2 or 5 minutes without input or in the background. The default is 2 minutes. Why: long enough to copy a few codes, short enough to limit exposure on a lost device.
- **Lock when leaving the app** locks as soon as the app goes to the background, is minimized or hidden. On desktop, moving to another window doesn't lock. Why: copying a code into another app moves the focus there, and locking then would make the setting unusable on desktop. The system file picker doesn't count as leaving.
- **The lock button** in the header shows the time left before auto-lock, such as "1:42". Selecting it locks the app. **Lock now** in Settings and the command palette does the same. [Keyboard shortcuts](platforms.md#keyboard-shortcuts) lists its shortcut.
- **Locking** overwrites the key in memory and closes the open account and pages. Unlocking returns to the same vault.
- **Another window.** If another window or tab of the app saved a change, this one locks the next time it saves, since its vaults are out of date. Its own change isn't saved: unlock and make it again.

## Biometric unlock

- **Where:** Android 9 and later, iOS and macOS. Windows, Linux and the web unlock with the passphrase only.
- **What is kept:** the app's key, in the system keystore or keychain, which releases it only after a check of the fingerprints or faces enrolled on the device. The device PIN doesn't release it. The passphrase is never stored, and the app never sees your biometric data.
- **Turning it on.** **Biometric unlock** on first run or in Settings asks for one biometric check. On first run, the passphrase is set only once the check passes; if it doesn't finish, the form stays open with the error. In Settings, it stays off and the app says so.
- **Unlocking.** The unlock screen asks for biometrics only when you choose **Use biometrics**, so a lock always shows the unlock screen first. A cancelled check can be tried again with the same button.
- **Android 9.** On Android 7 and 8, the secure storage releases a saved key without asking for a check, so biometric unlock there would open the vaults with no check at all. The switch is hidden there.
- **When the key is gone.** Adding or removing fingerprints or faces on the device makes the system drop the key. Biometric unlock then turns off and the app says so. Unlock with the passphrase and turn it on again in Settings.
- **Turning it off** asks for the passphrase, never biometrics, and removes the key from the device. Why: it can't be done with only the device and a finger.

## Access re-check

- Showing or copying a setup key and exporting accounts ask "Confirm it's you": biometrics while biometric unlock is on, or the passphrase.
- After a check, these don't ask again for one minute. Unlocking counts as a check. Locking ends that minute.
- Why biometrics may stand in: the system releases the key only to biometrics enrolled on the device, which proves the same person is there.
- Archiving and deleting forever ask for no passphrase, only a confirmation (archiving an account asks nothing and offers Undo). Why: archiving loses nothing. Someone holding the unlocked device could archive a vault and delete it forever with two confirmations; a backup is the protection against that. See [Archived accounts](accounts.md#archived-accounts) and [Archived vaults](getting-started.md#archived-vaults).

## Change passphrase

- **Change passphrase** in Settings asks for the current passphrase, never biometrics, and a new one that meets the same rule as on [first run](getting-started.md#first-run). A new passphrase that matches the current one is refused.
- Every vault is sealed again under a fresh key.
- Where the device supports it, the form has a **Biometric unlock** switch, set to the current choice. Left or turned on, the new key is saved after one biometric check (iOS and macOS replace a saved key without one). Turned off, the saved key is removed. If the check is cancelled, the passphrase still changes, biometric unlock turns off and the app says so.
- Backups made before still open only with the old passphrase, so the message offers **Back up**, and the backup reminder shows until the next backup.

Why the passphrase only: a new passphrase chosen after a biometric check would let someone with the device and a finger lock you out of your own vaults and backups.

## Passphrase fields

- Password managers, autofill, keyboard suggestions and keyboard learning are kept out of passphrase fields and import file passwords. Their text can't be copied or cut, even while shown. Pasting still works, since it is your own action. Keyboard suggestions and learning are also kept out of the setup key and setup link fields.
- Why: a passphrase saved in another app is only as safe as that app, a save prompt that appears during a biometric prompt cancels the check, and other apps can read the clipboard.
- On the web, the app also asks browser password-manager extensions to skip its fields. Most respect that, but a web page can't enforce it.
- Passphrases are normalized to Unicode NFC before the key is derived. Why: the same accented letter can arrive composed or decomposed depending on the keyboard and platform, and without this a passphrase typed on one device would not open its vaults on another.

## Clipboard

- A copied code or setup key is cleared from the clipboard after 30 seconds, unless you copied something else since. On the web, and on Android while the app is in the background, the app can't read the clipboard to check, so it clears it either way.
- Each platform keeps the copy as private as it can:
  - Android hides it from its clipboard preview.
  - iOS keeps it off your other devices and removes it itself after 30 seconds.
  - macOS keeps it off your other devices and asks clipboard managers to skip it.
  - Windows keeps it out of clipboard history and the cloud clipboard.
  - Linux asks clipboard managers to skip it.
  - The web can only clear it.
- Why: other apps can read the clipboard, and clipboard history and sync keep copies of what it held.

## Screen capture

- Android blocks screenshots and recordings.
- Windows and macOS keep the window out of screenshots, recordings and screen sharing, so the app can't be shown in a video call.
- iOS and Android cover the app in the app switcher.
- iOS screenshots, Linux and the web can't be blocked.

This is always on, with no setting. Why: codes and setup keys on screen are as secret as the vaults, and a screenshot or shared screen copies them. Desktop windows aren't covered when they lose focus, since that would get in the way of copying a code into another app.

## Network time

- Time-based codes follow network time, so they still work when the device clock is off. The app checks the time when it starts and whenever you return to it. Why: a device clock a minute off gives codes that servers refuse, and people rarely know their clock is wrong.
- Android 13 and later use the network time the system already has, with no request. The web asks the server the app came from, which already sees every visit, so it contacts no other site.
- Elsewhere (iOS, macOS, Windows, Linux, Android 12 and earlier, and later Android when the system has no network time yet), the app reads the time from cloudflare.com over HTTPS when it starts, then at most once an hour while it runs. Why: these give the app no network time to read.
- That request is the only one the app makes to another site. It carries no cookies, no user agent and nothing from your vaults, but Cloudflare sees the device's IP address. HTTPS keeps anyone on the network from shifting the time.
- A difference under half a second is ignored. If the device clock is set back, or set right, while the app runs, codes keep the right time. If it is moved forward any other way, codes follow it until the next check, since the app can't tell that from the device waking from sleep.
- **Clock** in Settings shows the last check: in step, how far the device clock is off, or not checked yet.
- On the web, a strict content security policy allows only the app's own files. The scanner, the rendering engine and every font are served by the app itself, so the page never contacts another site.

## Storage

- **Two copies.** On Android, iOS and desktop, the app keeps two copies of its vaults, each written to a temporary file and then renamed into place. It reads the second when the first is damaged. Why: an interrupted write or a damaged file still leaves one copy that reads.
- **Set aside and start over.** If neither copy can be read, the app says so and offers **Set aside and start over**. It renames the files, never deletes them, and starts empty, so you can restore your vaults from a backup. Why: renamed files can still be recovered by hand. Vaults saved by a newer version of the app are never set aside: the app asks you to update it instead.
- **The web** keeps the vaults in the browser's storage for the page's address, and sets damaged data aside the same way. Clearing the site's data removes the vaults.
- **System backups.** The app sends your vaults nowhere, but the system's own backups can copy its data folder: Time Machine on macOS, a roaming profile on Windows, iCloud or a computer backup on iOS, or a backup of your home folder on Linux. Those copies hold the sealed vaults and the unencrypted settings. Android cloud backup and device transfer are turned off. Why this matters: a copy away from the device can be guessed at without the wrong-passphrase wait, so only the passphrase's strength protects it.

## Imports and logs

- Import files are read with limits on size (8 MiB), account count (1,000) and the key-derivation costs and password slots an encrypted file asks for, so a crafted file can't stall the device. Only the authenticator fields are read. Pasted setup links have the same account limit.
- Passphrases, setup keys, codes and vault contents are never logged.

To report a vulnerability, see the [security policy](../../SECURITY.md).
