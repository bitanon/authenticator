# Decisions

Each entry records a lasting product or security decision, why it was made, and what would have to change to revisit it. Add an entry when you make a decision like these.

## A fresh build with no backward compatibility

The app had never been released when it was redesigned, so every stored format (vault payload, catalog and backup bundle) starts at version 1 and nothing reads data from earlier builds. Each format keeps its version field. After the first release, any change to a stored format bumps its version and adds a migration with tests.

**Revisit if** an earlier build turns out to have shipped to users.

## Nothing is deleted automatically

A deleted account goes to its vault's Trash and an archived vault to Archived vaults. Both stay, encrypted, until the user chooses Delete forever (or Empty trash, for accounts). There is no purge after a number of days. A setup key lost by mistake can lock someone out of an account for good, while a full trash only costs a little space. Archived vaults has no Empty: a vault holds many accounts, so it is deleted forever one at a time, and the page opens only from Settings, out of the daily path.

**Revisit if** stored trash grows large enough to matter on real devices; even then, ask before deleting.

## Archiving a vault, and deleting it forever, ask only for confirmation

A vault is never deleted in one step. **Archive vault** moves it to Archived vaults, where it stays encrypted, with its data and its cached biometric key, until the user restores it or deletes it forever. Archiving loses nothing, so it asks only for confirmation and offers Undo. Keeping the biometric key means a restored vault opens with biometrics again, with nothing to set up.

**Delete forever** asks a final confirmation, then removes the vault, its data and its cached biometric key. It asks for no passphrase or biometric check. The user chose this knowing that someone holding an unlocked device could archive a vault and delete it forever with two confirmations; a backup is the protection against that.

Where a vault's biometric unlock is on, a biometric check can stand in for its passphrase in every passphrase prompt: the system releases the vault's key only to strong biometrics enrolled on the device (no device PIN), which proves the same person is there. Turning biometric unlock off and changing the passphrase ask for the passphrase itself, never biometrics, so neither can be done with only the device and a finger. A new passphrase chosen after a biometric check would lock the owner out of their own vault and every device holding it.

**Revisit if** Delete forever should be harder to reach on a shared or lost device, or the key store starts accepting the device PIN.

## The user always chooses the passphrase

The app never generates or suggests a passphrase. A generated one tends to be saved nowhere and lost. A strength meter advises, and a minimum rule (8 characters with a letter, a number and a symbol) blocks the weakest choices. Any letter counts, in any case or script, so the rule never forces a mix of cases. A new passphrase or password is typed once, with a checklist of the rule and **Show** to check it, rather than typed twice.

**Revisit if** the app gains a safe place to hand a generated passphrase to, such as a password manager integration.

## Auto-lock after 2 minutes

The open vault locks after 2 minutes without input or in the background. That is long enough to copy a few codes and short enough to limit exposure on a lost device. The choices are 30 seconds, 1, 2 and 5 minutes, plus locking as soon as the app is left.

**Revisit if** users report locking too often during normal use.

## Screen-capture protection is always on

There is no setting. Android blocks screenshots, Windows and macOS keep the window out of screenshots, recordings and screen sharing, and iOS and Android cover the app in the app switcher. On desktop this also means the app can't be shown in a video call. Desktop windows aren't covered when they lose focus, because that would get in the way of copying a code into another app. iOS screenshots, Linux and the web can't be blocked.

**Revisit if** users need to share the app's screen, for example for support.

## The web build loads nothing from other sites

A strict content security policy allows only the app's own scripts, styles, images, fonts and workers. CanvasKit, the ZXing scanner and the fallback fonts for other scripts and emoji are served with the app, so no font request reaches Google. The fonts add about 35 MiB to the package, but browsers fetch only what a page needs.

**Revisit if** Flutter offers a smaller way to cover scripts outside Geist offline.

## Codes follow network time, asking another site only when needed

A time-based code depends on the clock, and a device clock a minute off gives codes that servers refuse. The app keeps an offset from network time and measures it in the background when it starts and when it returns, with no button, since people rarely know their clock is wrong. To reveal as little as possible, it prefers sources that send nothing new: Android 13 and later already hold network time, and the web reads the `Date` header of the server it came from. iOS, macOS, Windows, Linux and older Android have no such source, so the app reads the `Date` header of cloudflare.com, at most once an hour. HTTPS keeps anyone on the network from shifting the time, and the request carries no cookies or user agent, but Cloudflare sees the device's IP address. A stopwatch times the round trip, so a clock change during the check doesn't skew it, and differences under half a second count as measuring noise and are ignored.

**Revisit if** these platforms give apps their network time, or users ask to turn the check off.

## Vault metadata isn't encrypted

Vault names and the times a vault was changed, backed up or archived are stored unencrypted, so the locked vault list, the backup reminder and Archived vaults can show them without a passphrase. Codes, setup keys and account names stay encrypted.

**Revisit if** vault names become sensitive for users, for example by naming the services inside.

## Settings live in the catalog

Theme and auto-lock settings are saved with the vault list, in the same revision, rather than in a separate preferences store. That dropped the `shared_preferences` package and keeps one storage path to secure.

**Revisit if** a setting must be read before the catalog loads.

## One encrypted file per backup

A full backup is one `.anon` file sealed under a password the user chooses, holding each vault's own encrypted data. It replaced a ZIP with a generated password, which dropped the `archive` package and the second secret users had to store. Each backup is reopened before it is saved; the app can't re-read the saved file on every platform, so it says "checked", not "verified".

**Revisit if** backups need to hold something other than vaults.

## Passphrase fields keep password managers out

Passphrase and password fields opt out of autofill, so no password manager offers to fill or save them, and keyboards don't suggest or learn from them. Their text can't be copied or cut, even while shown, so it never reaches the clipboard where other apps can read it. A vault passphrase saved in another app is only as safe as that app, and a save prompt that appears while a biometric prompt is open cancels the check. Pasting still works, since it is the user's own action. On the web, `web/no-autofill.js` adds the attributes common browser extensions read as "skip this field", which most respect but none must.

**Revisit if** users ask to keep vault passphrases in their own password manager.

## Biometric unlock needs Android 9

On Android 6 to 8 the secure storage library releases a saved key without asking for a biometric check, so biometric unlock there would open the vault with no check at all. The app hides the switch below Android 9 (API 28), where the check is enforced, and the vault opens with its passphrase.

**Revisit if** the secure storage library enforces the check on older versions, or the minimum Android version rises to 9.

## Unit tests now, widget tests later

The unit tests cover the domain and data layers: code vectors, formats, imports, restore, and the trash and deletion rules, with real cryptography on a temporary folder. Widget and integration tests wait until the design settles. Screens were checked by hand in the web build at three widths.

**Revisit when** the screens stop changing week to week.

## The look extends the existing design

The redesign keeps the near-black (or light grey) ground, the amber accent, rounded cards and round brand tiles, and adds a soft glow, a segmented countdown ring and the vault seal. Three metal looks and an ink-blue look were tried as mockups and rejected.

The glow takes the open vault's color on that vault's pages, and the accent elsewhere. Beside the vault rail only the rail glows. The fine engraved curves stay on the vault cards and on the first-run page; other pages dropped them, since they competed with the content.

**Revisit if** the brand changes.

## A guard for rules the analyzer can't check

`tool/check_consistency.dart` fails CI on raw icons, colors, durations and sizes outside the shared files, on Dart files over 300 lines, and on dashes and hidden characters in any tracked file. Rules that only live in a document drift.

**Revisit if** a rule produces more exemptions than catches.
