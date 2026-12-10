# Features

Bitanon keeps one-time codes for two-step sign-in in encrypted vaults on your device. This page lists everything the app does. [Restore and trash](restore.md) explains backups, merging and deletion in detail.

## Passphrase and vaults

- **One passphrase.** The app has one passphrase, and it opens every vault. Unlocking opens them all, locking closes them all, and moving between vaults never asks again.
- **First run.** Choose your passphrase: the field, a checklist of the rule that ticks as you type, a strength meter and a reminder that a lost passphrase can't be recovered, plus a biometric unlock switch where the device supports it. You always choose the passphrase; the app never generates one, and you type it once (**Show** lets you check it). It needs at least 8 characters with a letter, a number and a symbol: any letter counts, in any case or script. The strength meter only advises. Done or Enter in a field only closes the keyboard: the **Set passphrase** button is the only way to set it. The app then opens with one vault, Personal. Below the form, **Restore from backup** brings back the vaults from a backup instead. On wide windows the introduction sits on the left with three short facts (encryption, the passphrase, backups) and the form in a card on the right.
- **Several vaults.** Vaults keep groups of accounts apart, such as work and family. Each has its own name, color, accounts and Trash. The color starts as one its ID picks; **Color** in Settings chooses another from six (Amber, Mint, Rose, Violet, Sky and Orange). It tints the vault's emblem and glow. The vault list (a rail on wide screens) shows each vault's account count. Up to 128 vaults, archived ones included.
- **New vault** asks only for a name. The vault opens with the rest.
- **Rename and Archive vault.** In Settings, or from a vault's menu (right-click or long-press).
- **Archived vaults.** **Archive vault** asks for confirmation, then moves the vault to **Archived vaults**, with **Undo** right after. Nothing in it is lost. Archived vaults opens only from Settings (in Backup). Tapping a vault there shows when it was created and how many accounts it holds, with **Restore**, which puts it back, and **Delete forever**, which asks a final confirmation, then removes the vault for good. Vaults are deleted forever one at a time; there is no button to empty them all. Nothing is ever deleted automatically.

## Unlock and auto-lock

- **Unlock screen.** The amber seal, the passphrase field and, where it's on, a biometric button. It opens every vault.
- **Wrong passphrases.** Each wrong passphrase makes the app wait before the next try: 1 second, then twice as long each time, up to 32 seconds. The wait is saved, so leaving the screen or restarting the app doesn't reset it, and every passphrase prompt waits the same.
- **Lock button.** The header shows the time left before auto-lock, such as "1:42". Selecting it locks the app.
- **Auto-lock.** The app locks after 30 seconds, 1, 2 or 5 minutes without input or in the background. The default is 2 minutes. **Lock when leaving the app** locks as soon as the app goes to the background, is minimized or hidden. On desktop, moving to another window doesn't lock, so you can paste a code there. The system file picker doesn't count as leaving.
- **Biometric unlock** (Android 9 and later, iOS and macOS). The app's key is kept in the system's secure storage after you agree. Turning it on asks for one biometric check. On first run, the passphrase is set only once the check passes; if it doesn't finish, the form stays open with the error. In Settings, it stays off and the app says so. If the saved key is gone, such as after fingerprints or faces are added or removed on the device, it turns off and the app says so; turn it on again with the passphrase. The passphrase is never stored. While it is on, the access re-check also offers **Use biometrics**. Turning it off and Change passphrase ask for the passphrase only.
- **Access re-check.** Revealing or copying a setup key and exporting accounts ask for biometrics or the passphrase, unless you proved access in the last minute. Locking ends that minute.

## Accounts and codes

- **Kinds.** Time-based codes (TOTP), counter-based codes (HOTP) and Steam Guard codes.
- **Copy.** Select an account to copy its code. Where its details show beside the list (windows 700 px and wider), the same click opens them there too. The clipboard is cleared after 30 seconds unless you copied something else since. Screen readers announce the copy. Copies stay as private as each platform allows: Android hides them from its clipboard preview, iOS keeps them off other devices, Windows keeps them out of clipboard history and the cloud clipboard, and macOS and Linux ask clipboard managers to skip them.
- **Countdown.** A segmented ring around each account counts down the code's period, and the code turns red in its last 5 seconds. Counter-based accounts show the ring unlit and a **Next code** button.
- **Network time.** Time-based codes follow network time, so they still work when the device clock is off. The app checks the time when it starts and whenever you return to it, with no button. Android 13 and later use the network time the system already has, and the web reads the time from the server the app came from, so neither sends a new request. Elsewhere, and on Android when the system has no network time, the app reads the time from cloudflare.com over HTTPS, at most once an hour. A difference under half a second is ignored. If the device clock is changed while the app runs, codes keep the right time until the next check. Settings shows the last check: in step, how far the device clock is off, or not checked yet.
- **Details.** The chevron, a long-press or a right-click opens an account, as does selecting it on wide windows: its code, the next code, its details, and the setup key behind a re-check.
- **Edit in place.** Change the service and account name from the details pane.
- **Pin.** Pinned accounts come first.
- **Search.** Matches word starts, then any part of a name, then near misses, so "gihtub" still finds GitHub. Enter copies the code when the top result matches what you typed, or when only one result is left.
- **Move or copy** an account to another vault in use. Both vaults are saved together.
- **Trash.** Deleting an account moves it to that vault's **Trash**, with **Undo** right after. Tapping an account there shows its details, with **Restore** and **Delete forever**, as in Archived vaults. **Empty trash** removes every account in it for good after a confirmation.

## Adding accounts

- **Scan a QR code** from the camera (Android, iOS, macOS and the web) or from an image (Android, iOS and macOS). This reads setup QR codes and Google Authenticator export QR codes.
- **Enter a setup key** by hand, choosing the kind, and the digits, period, algorithm or counter under **More options**. A pasted `otpauth://` link fills the form.
- **Import from a file:**
  - Aegis export, plain or encrypted.
  - 2FAS export, plain or encrypted.
  - Bitwarden JSON export. Only the authenticator keys are read; passwords and every other field are ignored.
  - andOTP plain export.
  - Ente Auth plain export, or any list of `otpauth://` links.
  - Files over 8 MiB are refused.
- **Review before saving.** Every scan and import opens a list where you tick the accounts to add and can rename them. Accounts already in the vault are marked and can't be ticked. Accounts this vault deleted start unticked.
- **Delete the export file.** After a plain (unencrypted) import, the app reminds you to delete the file, since it holds your setup keys unprotected.
- **An empty vault** shows the ways to add an account.

## Export

- **One account** gives its setup QR code.
- **Several accounts** give Google Authenticator transfer QR codes, 10 accounts each. Steam accounts and periods other than 30 seconds can't be transferred this way, and the app says which were left out.

## Backup and restore

- **Back up all vaults** saves every vault, archived ones included, with their accounts and Trash, in one encrypted `.anon` file. It opens with your passphrase: there is no separate backup password. There is no backup of a single vault: restoring lets you choose which vaults and accounts to bring.
- **Checked before saving.** The app reopens every backup before it is saved, so the message says "Backup checked and saved".
- **Reminder.** A banner appears when accounts or the passphrase have changed since the last backup, and its **Back up** button backs up all vaults. Dismissing it holds until the next change. **Backup reminder** in Settings turns the banner off.
- **Restore wizard.** It opens from first run, Settings (Backup) and the command palette, not from the vault list, since a restore is rare. Choose a file. A backup saved under the passphrase the app has now opens without a prompt; an older one asks for the passphrase the app had when it was saved. On first run, that passphrase becomes the app's. Then choose what to do with each vault (Add, Merge, Add as copy or Skip) and which accounts to bring, and review a summary. See [Restore and trash](restore.md).

## Settings

- **Vault card.** At the top, when Settings is opened from a vault: its emblem, name and account count.
- **This vault:** Rename, Color, Export accounts, Trash and Archive vault. From the vault list, Settings holds only the sections below.
- **Security:** Lock now, Change passphrase, Biometric unlock, Auto-lock (30 seconds to 5 minutes), Lock when leaving the app, and the clock check.
- **Change passphrase** asks for the current passphrase (never biometrics) and a new one, with the same checklist, strength meter and reminder as first run. A new passphrase that matches the current one is refused. Every vault is sealed again under a fresh key. Where the device supports it, the form has the same **Biometric unlock** switch as first run, set to the current choice. Left or turned on, the new key is saved after one biometric check (iOS and macOS replace a key already saved without one); turned off, the saved key is removed. If that check is cancelled, the passphrase still changes, biometric unlock is off and the app says so. Backups made before still open only with the old passphrase, so the message offers **Back up**, and the backup reminder shows until the next backup.
- **Appearance:** System, Light or Dark theme, chosen from small previews.
- **Backup:** Back up all vaults, Backup reminder, Restore from backup and Archived vaults.
- **Keyboard:** the list of shortcuts, on desktop and the web.
- **About:** the version, what the app does and doesn't do (it works offline, how vaults are sealed, which codes it makes), and links to the source code, issues, bitanon.dev, the two libraries it is built on (cipherlib and hashlib), the privacy policy and the licenses of the app's fonts and packages.

While the app is locked, as on first run, Settings opens from the button at the top right and holds only Appearance, Keyboard and About.

The command palette also changes settings: type "theme", "auto-lock", "lock when leaving" or "backup reminder".

Settings are stored beside the encrypted vaults, so they apply while the app is locked, and survive a restart.

## Keyboard

| Keys | Action |
| --- | --- |
| Ctrl+F or Cmd+F | Search accounts |
| Enter in search | Copy the matching code |
| Esc | Clear the search, then leave it |
| Up and Down arrows | Move through accounts and command results |
| Ctrl+K or Cmd+K | Command palette: actions, vaults and accounts |
| Ctrl+L or Cmd+L (on the web, Ctrl+Shift+L or Cmd+Shift+L) | Lock |
| Ctrl+, or Cmd+, | Settings |

Every form submits with Enter and closes with Esc, except where you choose a new passphrase (first run and Change passphrase): there Enter only closes the keyboard, and only the form's button submits.

## Security and privacy

- **Encryption.** Every vault is sealed with AES-256-GCM under a key derived from the passphrase with Argon2id (64 MiB, 3 passes). Vault names, colors and dates are sealed with the accounts. The sealed data is marked as the app's own or as a backup, so one can't be swapped for the other. A lost passphrase can't be recovered.
- **One save at a time.** All vaults are saved together as one revision, so an interrupted save never leaves half a change.
- **Unencrypted details.** Only the settings, whether biometric unlock is on, the count of recent wrong passphrases and when you last backed up or dismissed the backup reminder are stored unencrypted, so the locked app keeps its theme and auto-lock and the wrong-passphrase wait works without the passphrase. Nothing about the vaults is readable while the app is locked.
- **Damaged storage.** The app keeps two copies of its vaults and reads the second when the first is damaged. If neither can be read, it says so and offers to set them aside and start over; the files are renamed, never deleted, and a backup brings the vaults back.
- **Passphrases on any keyboard.** Passphrases are normalized to Unicode NFC, so an accented letter typed on any platform opens the same vaults.
- **On the device only.** Vaults never leave the device except in backups you save. Android cloud backup and device transfer are turned off.
- **Screen capture.**
  - Android blocks screenshots and recordings.
  - Windows and macOS keep the window out of screenshots, recordings and screen sharing, so the app can't be shown in a video call.
  - iOS and Android cover the app in the app switcher.
  - iOS screenshots, Linux and the web can't be blocked.
- **Web.** A strict content security policy allows only the app's own files. The scanner, the rendering engine and all fonts are served by the app itself, so the page never contacts another site.
- **Network.** The only request the app makes to another site is the time check to cloudflare.com, on the platforms that need it. It carries no cookies, no user agent and nothing from your vaults, but Cloudflare sees the device's IP address. HTTPS keeps anyone on the network from shifting the time.
- **Passphrase fields.** Password managers, autofill and keyboard suggestions and learning are kept out of passphrase fields and import file passwords, and their text can't be copied or cut, even while shown. Pasting still works. On the web, the app also asks browser password-manager extensions to skip its fields; most of them respect that, but a web page can't enforce it.
- **Logs.** Passphrases, setup keys, codes and vault contents are never logged.
- **Imports.** Import files are read with limits on size, account count and the key-derivation costs an encrypted file asks for, so a crafted file can't stall the device.
- **Privacy policy.** The app collects nothing. The policy is in [privacy](privacy.md) and at bitanon.dev/authenticator/privacy.

## Accessibility

- Every button has a label, and codes are read digit by digit.
- Text stays usable at 200% size.
- Keyboard focus is always visible.
- Colors meet WCAG AA contrast in both themes.
- Animations stop when the system asks for reduced motion.

## Layouts

- **Phones and narrow windows** (under 700 px): one page at a time.
- **Medium** (700 to 1099 px): accounts and details side by side, with a vault switcher in the header.
- **Wide** (1100 px and wider): the vault rail, accounts and details.
- Prompts open as bottom sheets on phones and as dialogs on wider screens.
- Desktop windows open at 1200 by 800, centered, and can't shrink below 380 by 600.

## Platforms

| Feature | Android | iOS | macOS | Windows | Linux | Web |
| --- | --- | --- | --- | --- | --- | --- |
| Camera scanning | Yes | Yes | Yes | No | No | Yes |
| QR from an image | Yes | Yes | Yes | No | No | No |
| Biometric unlock | 9 and later | Yes | Yes | No | No | No |
| Screenshot blocking | Yes | No | Yes | Yes | No | No |
| App switcher cover | Yes | Yes | No | No | No | No |
| Network time with no new request | 13 and later | No | No | No | No | Yes |
| File import, backup and restore | Yes | Yes | Yes | Yes | Yes | Yes |
