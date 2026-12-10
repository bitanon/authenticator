# Decisions

Each entry records a lasting product or security decision, why it was made, and what would have to change to revisit it. Add an entry when you make a decision like these.

## A fresh build with no backward compatibility

The app had never been released when it was redesigned, so every stored format (the stored revision, the encrypted vaults inside it and the backup) starts at version 1 and nothing reads data from earlier builds. Each format keeps its version field. After the first release, any change to a stored format bumps its version and adds a migration with tests.

**Revisit if** an earlier build turns out to have shipped to users.

## One passphrase for the app

The app has one passphrase, set on first run, and it opens every vault. Vaults stay as a way to keep groups of accounts apart, such as work and family, each with its own Trash. An earlier design gave each vault its own passphrase, a separate backup password and a cached biometric key per vault. In practice that meant more secrets to remember, a prompt to move an account between vaults or to restore into one, and a lock state per vault that was hard to follow. One passphrase makes every vault open together, lock together, back up together and move accounts without a prompt.

Every vault, with its name, color and dates, is sealed in one envelope under one Argon2id key. There is one cached biometric key, one wrong-passphrase wait and one auto-lock deadline. A vault that needs a different secret, such as one shared with someone else, isn't supported.

**Revisit if** users need a vault that someone else can open without opening the rest.

## Nothing is deleted automatically

A deleted account goes to its vault's Trash and an archived vault to Archived vaults. Both stay, encrypted, until the user chooses Delete forever (or Empty trash, for accounts). There is no purge after a number of days. A setup key lost by mistake can lock someone out of an account for good, while a full trash only costs a little space. Archived vaults has no Empty: a vault holds many accounts, so it is deleted forever one at a time, and the page opens only from Settings, out of the daily path.

**Revisit if** stored trash grows large enough to matter on real devices; even then, ask before deleting.

## Archiving a vault, and deleting it forever, ask only for confirmation

A vault is never deleted in one step. **Archive vault** moves it to Archived vaults, where it stays encrypted with its data until the user restores it or deletes it forever. Archiving loses nothing, so it asks only for confirmation and offers Undo.

**Delete forever** asks a final confirmation, then removes the vault and its data. It asks for no passphrase or biometric check. The user chose this knowing that someone holding an unlocked device could archive a vault and delete it forever with two confirmations; a backup is the protection against that.

Where biometric unlock is on, a biometric check can stand in for the passphrase when unlocking and in the access re-check: the system releases the app's key only to strong biometrics enrolled on the device (no device PIN), which proves the same person is there. Turning biometric unlock off and changing the passphrase ask for the passphrase itself, never biometrics, so neither can be done with only the device and a finger. A new passphrase chosen after a biometric check would lock the owner out of their own vaults and every backup.

**Revisit if** Delete forever should be harder to reach on a shared or lost device, or the key store starts accepting the device PIN.

## The user always chooses the passphrase

The app never generates or suggests a passphrase. A generated one tends to be saved nowhere and lost. A strength meter advises, and a minimum rule (8 characters with a letter, a number and a symbol) blocks the weakest choices. Any letter counts, in any case or script, so the rule never forces a mix of cases. A new passphrase is typed once, with a checklist of the rule and **Show** to check it, rather than typed twice.

**Revisit if** the app gains a safe place to hand a generated passphrase to, such as a password manager integration.

## Auto-lock after 2 minutes

The app locks after 2 minutes without input or in the background. That is long enough to copy a few codes and short enough to limit exposure on a lost device. The choices are 30 seconds, 1, 2 and 5 minutes, plus locking as soon as the app is left.

**Revisit if** users report locking too often during normal use.

## Screen-capture protection is always on

There is no setting. Android blocks screenshots, Windows and macOS keep the window out of screenshots, recordings and screen sharing, and iOS and Android cover the app in the app switcher. On desktop this also means the app can't be shown in a video call. Desktop windows aren't covered when they lose focus, because that would get in the way of copying a code into another app. iOS screenshots, Linux and the web can't be blocked.

**Revisit if** users need to share the app's screen, for example for support.

## The web build loads nothing from other sites

A strict content security policy allows only the app's own scripts, styles, images, fonts and workers. CanvasKit, the ZXing scanner and the fallback fonts for other scripts and emoji are served with the app, so no font request reaches Google. The fonts add about 35 MiB to the package, but browsers fetch only what a page needs.

**Revisit if** Flutter offers a smaller way to cover scripts outside Geist offline.

## Codes follow network time, asking another site only when needed

A time-based code depends on the clock, and a device clock a minute off gives codes that servers refuse. The app keeps an offset from network time and measures it in the background when it starts and when it returns, with no button, since people rarely know their clock is wrong. To reveal as little as possible, it prefers sources that send nothing new: Android 13 and later already hold network time, and the web reads the `Date` header of the server it came from. iOS, macOS, Windows, Linux and older Android have no such source, so the app reads the `Date` header of cloudflare.com, at most once an hour. HTTPS keeps anyone on the network from shifting the time, and the request carries no cookies or user agent, but Cloudflare sees the device's IP address. A stopwatch times the round trip, so a clock change during the check doesn't skew it, and differences under half a second count as measuring noise and are ignored. Between checks, the stopwatch also catches the device clock being changed: a clock set back keeps the same time, and a clock set forward by about the offset was corrected, so the offset goes. Any other jump forward may be the device waking from sleep, so the offset stays until the next check.

**Revisit if** these platforms give apps their network time, or users ask to turn the check off.

## Vault names are encrypted too

Vault names, colors and dates are sealed with the accounts, so a locked app shows nothing about the vaults, not even how many there are. One passphrase opens every vault at once, so the locked app has no vault list to show. Only the settings, whether biometric unlock is on, the wrong-passphrase count and two backup times are stored unencrypted, beside the sealed vaults, so the theme, auto-lock and the wait work while the app is locked.

The backup times (when the last backup was saved, and when its reminder was dismissed) moved out of the sealed vaults. Recording a backup then saves a small change instead of sealing every vault again, and a backup still counts when the app locked while its file was being saved. They show when the user last backed up, but nothing about the vaults.

**Revisit if** the locked app needs to show something about the vaults, or the backup times need to be hidden too.

## Settings are stored beside the vaults

Theme and auto-lock settings are saved in the same revision as the sealed vaults, rather than in a separate preferences store. That dropped the `shared_preferences` package and keeps one storage path to secure.

**Revisit if** a setting must be read before the stored revision loads.

## One encrypted file per backup, always of every vault

A backup is one `.anon` file holding every vault, archived ones included, sealed under the app's own key, so it opens with the passphrase. There is no backup password to choose or remember. It replaced a ZIP with a generated password, which dropped the `archive` package. Each backup is reopened before it is saved; the app can't re-read the saved file on every platform, so it says "checked", not "verified".

There is no backup of a single vault. One kind of file means one file to keep safe, and the restore wizard already lets the user choose which vaults and accounts to bring back. Archived vaults are in backups, so archiving a vault never takes it out of the user's safety net.

A backup saved under the passphrase the app has now opens without a prompt. After a passphrase change, older backups ask for the passphrase they were saved under; that check runs against the file, not the app, so it doesn't add to the wrong-passphrase wait. On first run, the passphrase that opens the backup becomes the app's, so the user has one passphrase to remember, and devices restored from the same backup open each other's backups without a prompt.

**Revisit if** backups need to hold something other than vaults, or users need to hand one vault to someone else.

## Passphrase fields keep password managers out

Passphrase and password fields opt out of autofill, so no password manager offers to fill or save them, and keyboards don't suggest or learn from them. Their text can't be copied or cut, even while shown, so it never reaches the clipboard where other apps can read it. A passphrase saved in another app is only as safe as that app, and a save prompt that appears while a biometric prompt is open cancels the check. Pasting still works, since it is the user's own action. On the web, `web/no-autofill.js` adds the attributes common browser extensions read as "skip this field", which most respect but none must.

**Revisit if** users ask to keep vault passphrases in their own password manager.

## Biometric unlock needs Android 9

On Android 6 to 8 the secure storage library releases a saved key without asking for a biometric check, so biometric unlock there would open the vault with no check at all. The app hides the switch below Android 9 (API 28), where the check is enforced, and the app opens with the passphrase.

**Revisit if** the secure storage library enforces the check on older versions, or the minimum Android version rises to 9.

## Unit tests now, widget tests later

The unit tests cover the domain and data layers: code vectors, formats, imports, restore, and the trash and deletion rules, with real cryptography on a temporary folder. Widget and integration tests wait until the design settles. Screens were checked by hand in the web build at three widths.

**Revisit when** the screens stop changing week to week.

## The look extends the existing design

The redesign keeps the near-black (or light grey) ground, the amber accent, rounded cards and round brand tiles, and adds a soft glow, a segmented countdown ring and the vault seal. Three metal looks and an ink-blue look were tried as mockups and rejected.

The glow takes the open vault's color on that vault's pages, and the accent elsewhere. Beside the vault rail only the rail glows. The fine engraved curves stay on the vault cards and on the first-run page; other pages dropped them, since they competed with the content.

**Revisit if** the brand changes.

## A brand of its own: the bit b and the engraved seal

Bitanon Authenticator is the first Bitanon product, so its icon sets the brand. Lock and countdown ring icons were tried first and rejected as generic. The mark is a lowercase b built from a 1 and a 0, and the style is guilloche, the security-print engraving of banknotes, which grows out of the app's engraved curves. The icon is the vault seal with a guilloche rim and the b on the amber disc, and the app shows the same b on its unlock seal and beside its name. Every icon, store graphic and banner is drawn in code in `brand/`, so a change to the mark reaches every size and platform at once.

## A guard for rules the analyzer can't check

`tool/check_consistency.dart` fails CI on raw icons, colors, durations and sizes outside the shared files, on Dart files over 300 lines, and on dashes and hidden characters in any tracked file. Rules that only live in a document drift.

**Revisit if** a rule produces more exemptions than catches.

## Passphrases are normalized before key derivation

A passphrase is turned into Unicode NFC before Argon2id, using the small `unorm_dart` package. The same accented letter can arrive composed or decomposed depending on the keyboard and platform, and without this a passphrase typed on one device would not open its vault on another.

**Revisit if** Dart gains normalization of its own; the result must stay the same, or the stored format needs a migration.

## The wrong-passphrase wait outlasts a restart

Each wrong passphrase doubles the wait before the next try, up to 32 seconds, and the count and end of the wait are stored beside the sealed vaults. Closing and reopening the app doesn't reset them. A device clock set back can't stretch the wait past the longest one.

**Revisit if** people lock themselves out in normal use; the wait is short by design, since Argon2id already makes each guess slow.

## Two copies of the stored vaults, and nothing thrown away

The native app writes its vaults twice, each through a temporary file and a rename, and reads the second copy when the first is damaged. When neither can be read, the app says so and offers to set them aside and start over: it renames the files rather than deleting them, so they can still be recovered by hand. A restore from a backup brings the vaults back.

**Revisit if** a platform offers atomic replacement that makes the second copy pointless.

## Lock when leaving means the app is hidden

**Lock when leaving the app** locks when the app goes to the background, is minimized or hidden, not when a desktop window merely loses focus. Copying a code into another app moves the focus there, and locking then would make the setting unusable on desktop.

**Revisit if** a platform reports a reliable signal for the screen being locked or shared.

## Copied codes are private and short-lived

A copied code or setup key is cleared from the clipboard after 30 seconds, unless something else was copied since. Each platform also keeps it as private as it can: Android hides it from the clipboard preview, iOS keeps it on the device and lets the system remove it, Windows keeps it out of clipboard history and the cloud clipboard, and macOS and Linux mark it so clipboard managers skip it. The web can only clear it.

**Revisit if** users need codes to stay on the clipboard longer, for example on slow remote desktops.

## Open source under the BSD 3-Clause license

The app is published under the BSD 3-Clause license, like cipherlib and hashlib, so anyone can check how their secrets are kept. About links to the source, to problem reports and to the licenses of the app's fonts and packages.

**Revisit if** the project's ownership or the libraries' licenses change.

## Releases are signed in CI and carry their provenance

The packaging workflow signs each platform's packages when that platform's secrets are set, and leaves the rest unsigned, so it works before every account is in place. Each release lists SHA-256 checksums of its files and a build provenance attestation, so anyone can check that a download came from this repository's workflow.

**Revisit if** a store or platform requires signing that CI can't do, such as hardware-held keys.
