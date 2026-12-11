# Vault security

How the code keeps accounts safe on the device: the key, the sealed envelope, the session, storage, biometric unlock, backups and the other guards. The [security guide](../guide/security.md) says what the app does and why, for the people who use it; this page shows where and how the code does it, and leaves the user-facing rules there. [Formats](formats.md) gives the exact byte layout and [architecture](architecture.md) the folders.

No design is unbreakable. This one aims for three things: what is stored is useless without the passphrase, the key lives in memory only while the app is unlocked, and every step that touches the key can be checked in one place. [What it does not protect against](#what-it-does-not-protect-against) lists the limits.

## The pieces

```mermaid
flowchart LR
  UI["Screens and shared UI"] -->|"AppScope.appOf"| AC["AppController<br/>logic/state"]
  AC --> SC["SessionController<br/>vault/session"]
  AC --> ACT["Vault, account, passphrase,<br/>backup and restore actions<br/>vault/actions"]
  ACT --> SC
  SC --> VC["VaultCredentials<br/>passphrase checks and the wait"]
  SC --> BK["BiometricKey<br/>the one cached key"]
  SC --> AL["AutoLock"]
  SC --> VS["VaultSession<br/>key, salt, decrypted vaults"]
  VC --> CR["VaultCrypto<br/>Argon2id and AES-256-GCM"]
  VS --> CR
  SC --> ST["VaultStore<br/>one queue, numbered revisions"]
  ST --> RP["VaultRepository<br/>two files, or IndexedDB"]
  BK --> KS["SecureKeyStore<br/>Keychain or Keystore"]
```

- The UI never holds a key. It reaches the vault only through `AppController`, and each change runs as one action.
- `SessionController` owns the one open `VaultSession`. Every change to the vaults of an unlocked app runs inside `withSession`, in the store's queue, and checks that the session it started with is still the open one. First run goes through `begin` instead. Settings and the backup marks are queued without a session check: they hold no vault data, and a backup saved just before a lock still counts.
- `VaultCrypto` is the only code that encrypts or decrypts the vaults and backups (the Aegis and 2FAS readers decrypt only the file being imported), and `BiometricKey` the only code that touches the cached key.

## The key

```mermaid
flowchart LR
  P["Passphrase, typed"] --> N["Unicode NFC"]
  N --> A["Argon2id<br/>64 MiB, 3 passes, 1 lane"]
  S["Salt<br/>16 random bytes"] --> A
  A --> K["Key<br/>32 bytes"]
```

- **Argon2id with 64 MiB, 3 passes and 1 lane** turns the passphrase and a 16-byte random salt into a 32-byte key (`vault/crypto/derive_vault_key.dart`). **Why:** each guess costs 64 MiB of memory and real time, which makes guessing a stolen file slow on any hardware, GPUs included.
- **NFC first.** The passphrase is normalized to Unicode Normalization Form C, so the same passphrase typed on any keyboard makes the same key.
- **Off the UI thread.** Derivation runs in an isolate, or in `web/kdf-worker.js` on the web (`utils/kdf/`), so the app stays responsive while it works.
- **A new salt with every new passphrase.** Setting the passphrase on first run and Change passphrase each draw a fresh salt, so a passphrase set again makes a new key. A first-run restore draws none: it keeps the backup's key and salt, so the device that saved the backup and the devices restored from it share one key.
- **One passphrase, chosen by the user.** The app never generates one. A new passphrase needs 8 or more characters with a letter, a number and a symbol (`vault/rules/passphrase_rules.dart`).

## The envelope

Every vault, with its name, dates, accounts and archived accounts, is sealed in one envelope:

```
bitanon.1.<id>.<salt>.<nonce | ciphertext | tag>
\_____________ header _______/\______ body ______/
```

- **AES-256-GCM** with a fresh 12-byte random nonce for every seal and a 16-byte tag. A changed byte anywhere makes opening fail.
- **The header is authenticated** as associated data. **Why:** the envelope ID and the salt can't be swapped or edited without the tag failing.
- **Two envelope IDs.** The app's own data is `vaults` and a backup file is `backup`, so neither opens as the other, even under the same key.
- **Bounded.** An envelope over 64 MiB, or with a header that doesn't fit the format, is refused before any key is derived.

```mermaid
flowchart TB
  D["VaultData<br/>every vault"] -->|"VaultCodec.encode"| J["JSON"]
  J -->|"AES-256-GCM<br/>key, random nonce,<br/>header as associated data"| E["Envelope<br/>bitanon.1.vaults..."]
  E -->|"VaultStore.commit"| R["Revision n+1"]
```

## What is stored, and what is not encrypted

The device stores one numbered revision. Only three small parts of it are readable without the passphrase, because the app needs them while locked:

| Part | Encrypted | Holds |
| --- | --- | --- |
| `data` | Yes, in the envelope | Every vault: names, dates, colors, accounts, setup keys, archived accounts and deletion records |
| `settings` | No | Theme, auto-lock time, lock when leaving, backup reminder |
| `lock` | No | Whether biometric unlock is on, and the wrong-passphrase wait |
| `backup` | No | When the last backup was saved and when its reminder was dismissed |

Nothing else is written: no passphrase and no log of codes. The key is written only while biometric unlock is on, to the system's secure storage behind a biometric check, as [biometric unlock](#biometric-unlock) describes.

## Unlocking

```mermaid
sequenceDiagram
  actor User
  participant U as Unlock screen
  participant S as SessionController
  participant Q as VaultStore queue
  participant C as VaultCredentials
  participant K as VaultCrypto
  User->>U: Types the passphrase
  U->>S: unlock(passphrase)
  S->>Q: queue
  Q->>C: checkPassphrase
  C->>C: Still waiting after wrong ones? Throw tooManyTries
  C->>K: openWithCredential
  K->>K: Argon2id off the UI thread, then AES-GCM open
  alt Wrong passphrase
    K-->>C: wrongCredential
    C->>Q: Save the longer wait in the lock state
    C-->>U: Error with the wait
  else Right passphrase
    K-->>C: Decrypted JSON and key
    C->>Q: Clear the wait
    C-->>S: Opened envelope
    S->>S: Locked meanwhile? Wipe the result
    S->>S: Open the session, start auto-lock
  end
```

- **The wait after wrong passphrases.** `VaultCredentials` keeps the count of wrong passphrases and when the wait ends (`WrongTries`) in the stored lock state, and `PassphraseWait` (`vault/session/passphrase_wait.dart`) sets it: 1 second, doubling up to 32. A wait longer than 32 seconds can only come from a clock set back, so it is cut to 32 seconds from now. The right passphrase clears it; Change passphrase clears it in the save that seals the vaults under the new key.
- **Every passphrase check goes through `VaultCredentials`**, so the wait covers every prompt the [guide](../guide/security.md#wrong-passphrases) lists. Opening an older backup is the one exception: `RestoreActions.openWithPassphrase` checks the file, which can be copied and guessed at elsewhere anyway.
- **A check while unlocked doesn't decrypt again.** `confirm` derives a key from the typed passphrase with the session's salt and compares it with a copy of the session key in constant time (`sameKey`).
- **A late result is wiped.** Each lock moves an epoch on. An unlock that finishes after a lock, or after its screen went away, wipes its key instead of opening the app.

## The session and locking

```mermaid
stateDiagram-v2
  [*] --> Locked
  Locked --> Unlocked: Passphrase or biometric check
  Unlocked --> Unlocked: An action saves revision n+1
  Unlocked --> Locked: Lock, from the button, shortcut or palette
  Unlocked --> Locked: Auto-lock deadline passes
  Unlocked --> Locked: App leaves the screen, when set
  Unlocked --> Locked: Its next save finds another window saved first
  note right of Locked
    The key is overwritten with zeros,
    every page closes, queued work
    for the old session is refused.
  end note
```

- **The key lives only in the open `VaultSession`.** A lock overwrites it with zeros, drops the decrypted vaults, closes every page and refuses work queued for the old session (`AppError.sessionChanged`).
- **`AutoLock`** (`vault/session/auto_lock.dart`) keeps one deadline. `app.dart` calls `touch()` on every pointer and key event, `check()` every `checkEvery` (1 second) and when the app resumes, and `hidden()` when the app is hidden. `check()` also locks when the clock was set back past the deadline. `hidden()` locks at once when **Lock when leaving the app** is on, unless `whileAway` covers a system file dialog. The guide lists [the times and settings](../guide/security.md#locking).
- **Anything else that holds decrypted data keeps auto-lock running.** `hold()` keeps the deadline while the app is locked or unlocked; the restore wizard takes one while a backup is open, so an idle wizard still locks.
- **A stale save locks this window.** Storage only accepts the direct successor of the revision it holds. When another window saved first, storage refuses this window's next save (`AppError.staleRevision`), and this window reloads and locks, so it never saves over newer vaults with older ones. Nothing watches for the other window's save, so this happens at the next save, a settings change included.
- **Keys are copied before a wait.** A lock can come during a biometric prompt or a key derivation, so code that waits works on a copy (`withKeyCopy`) and checks the session again after each wait (`session.ensure(open)`).

## Saving

```mermaid
sequenceDiagram
  participant A as Action
  participant S as SessionController
  participant Q as VaultStore
  participant R as VaultRepository
  A->>S: withSession(change)
  S->>Q: queue, after every change before it
  Q->>S: Is the session still the open one?
  S->>S: Apply the change to a copy of the vaults
  S->>S: Seal every vault, with a fresh nonce
  S->>Q: commit(data)
  Q->>R: Save revision n+1
  alt Another window saved first
    R-->>Q: Stale
    Q->>S: Reload and lock
  else Saved
    R-->>Q: Done
    Q-->>S: Revision n+1 is current
  end
```

- **One queue, one revision per change.** Changes never interleave, and each one is saved whole or not at all.
- **Two copies natively.** The revision is written to `vaults.json` and then `vaults.copy.json` in the app's support folder, each to a `.pending` file that is then renamed over the old one, under an exclusive file lock every window shares. A crash mid-write leaves at least one whole copy. On the web, one IndexedDB transaction reads the stored revision and writes its successor.
- **Nothing stored is deleted in code.** When neither copy reads, the app offers **Set aside and start over**, which renames them to `unreadable-*` and keeps them. Vaults saved by a newer version are never set aside: the app asks for an update instead ([formats](formats.md#versions-and-migrations)).

## Biometric unlock

```mermaid
sequenceDiagram
  actor User
  participant P as PassphraseActions
  participant S as SessionController
  participant C as VaultCredentials
  participant B as BiometricKey
  participant K as SecureKeyStore
  participant OS as Keychain or Keystore
  Note over User,OS: Turning it on, while unlocked
  P->>B: turnOn(copy of the key), inside withSession
  B->>K: enroll
  K->>OS: Save, behind one biometric check
  B->>B: Store biometric: on in the lock state
  Note over User,OS: Unlocking
  S->>C: openWithCachedKey
  C->>B: read
  B->>K: readKey
  K->>OS: Release the key
  OS->>User: Biometric check
  User-->>OS: Passes
  OS-->>B: Key
  B-->>C: Key
  C->>C: Open the vaults with it
  alt Key gone or no longer opens the vaults
    C->>B: Forget it, turn biometric unlock off
    C-->>User: Biometric unlock stopped working
  else Opened
    C-->>S: Open the session
  end
```

- **One cached key, in the system's secure storage.** It is the same key the passphrase makes, saved by `SecureKeyStore` (`vault/storage/secure_key_store.dart`) under one name. Only `BiometricKey` (`vault/session/biometric_key.dart`) reads, checks, replaces or forgets it. The passphrase itself is never stored.
- **The storage options** decide what releases it:

  | Platform | Stored in | Released by |
  | --- | --- | --- |
  | Android 9 and later | The Keystore, through `AndroidOptions.biometric` | A strong biometric check on every read. A new fingerprint invalidates the key, and `resetOnError` then drops it |
  | iOS | The Keychain, `passcode` (only while a device passcode is set, this device only), with `biometryCurrentSet` | Face ID or Touch ID with the enrollment the key was saved under |
  | macOS | The data protection keychain, `unlocked_this_device`, with `biometryCurrentSet` | Touch ID with the enrollment the key was saved under |

  Before Android 9 the storage saves and releases the key without a check, so `SecureKeyStore` reports no support there (`_firstAndroidSdk`). Windows, Linux and the web have no cached key.
- **`enroll` makes exactly one check.** On Android saving the key asks for it; elsewhere `Biometric.authenticate` asks before the save. A failed or cancelled check throws `AppError.biometricCheckFailed` and caches nothing.
- **A key that stops working is forgotten.** `VaultCredentials.openWithCachedKey` throws `AppError.biometricStopped` after forgetting a key that is gone or no longer opens the vaults, and the lock state turns biometric unlock off.
- **Change passphrase** replaces the cached key with the new one, or turns biometric unlock off when that fails (`changePassphrase` returns which). The [guide](../guide/security.md#biometric-unlock) covers what the user sees.

## The access re-check

Showing or copying a setup key and exporting accounts check access again first:

```mermaid
flowchart TB
  A["Sensitive action"] --> G{"Checked within<br/>the last 60 seconds?"}
  G -->|Yes| OK["Go ahead"]
  G -->|No| B{"Biometric unlock on?"}
  B -->|Yes| BC{"Biometric check passes<br/>and the cached key<br/>matches the session's?"}
  BC -->|Yes| OK
  BC -->|No| P
  B -->|No| P["Ask for the passphrase<br/>with the wait"]
  P -->|Right| OK
  P -->|Wrong| W["Wait, then ask again"]
```

`AccessCheck` (`vault/session/access_check.dart`) is bound to the session open when it began, so a lock in the middle ends it. **Why:** an unlocked phone left on a table shows codes, which change every 30 seconds, but not the setup keys behind them.

## Backups and restore

```mermaid
flowchart LR
  subgraph Save
    V["Every vault,<br/>archived ones included"] --> SB["Seal under the app's<br/>key and salt, ID backup"]
    SB --> CK["Open it again"]
    CK --> F[".anon file"]
  end
  subgraph Restore
    F --> H{"Same salt as<br/>the app's key?"}
    H -->|Yes| O["Open with the app's key"]
    H -->|No| AP["Ask for the passphrase<br/>it was saved under"]
    AP --> O
    O --> C["Choose vaults and accounts"]
    C --> M["Save as one revision"]
  end
```

- **A backup is sealed like the vaults.** `BackupBundle.seal` (`vault/storage/backup_bundle.dart`) seals every vault under the app's key and salt with the envelope ID `backup`, then opens the result again, so a file that wouldn't restore is never handed out. `BackupActions.saveBackup` records the time only after the save dialog reports the file saved.
- **The header is checked before anything is asked.** `RestoreActions.openWithAppKey` reads the header with the expected ID `backup`, so any other file is refused at once. When its salt matches the session's, a copy of the session key opens it; otherwise the wizard asks for the passphrase it was saved under.
- **An older backup's passphrase adds no wait.** `openWithPassphrase` derives a key from the file's salt and runs outside `VaultCredentials`: the file can be copied and guessed at elsewhere anyway, and Argon2id is what slows that down.
- **The restore wizard owns the opened key.** `RestoreSession` (`logic/state/restore_session.dart`) keeps auto-lock running while a backup is open, wipes the backup's key when it closes, and wipes a result that arrives after its prompt closed or the screen left.
- **A merge never brings back what this device archived or deleted.** Each vault keeps a deletion record, `accountCredentialFingerprint` (a SHA-256 hash of the credential), for every account archived or moved out of it, and `RestoreEntry.mergeInto` leaves those accounts out. [Backup and restore](../guide/backup-restore.md) charts the choices and the merge for users.

## Guards around the vault

Where each guard lives. The [security guide](../guide/security.md) says what each one does for the user, per platform.

| Guard | Code |
| --- | --- |
| [Clipboard](../guide/security.md#clipboard) | `copyText` (`shared/copy_text.dart`) is the only way to copy a code or setup key. It calls `copySensitive` (`services/clipboard.dart`), which each runner implements: Android marks the clip `EXTRA_IS_SENSITIVE` (`MainActivity.kt`), iOS copies it `localOnly` with a 30 second expiry (`AppDelegate.swift`), macOS copies it for this Mac only and adds `org.nspasteboard.ConcealedType` (`MainFlutterWindow.swift`), Windows adds the formats that keep it out of clipboard history, the cloud clipboard and monitors (`flutter_window.cpp`), and Linux adds `x-kde-passwordManagerHint` (`my_application.cc`). The app clears it after 30 seconds. |
| [Screen capture](../guide/security.md#screen-capture) | `FLAG_SECURE` on Android (`MainActivity.kt`), `WDA_EXCLUDEFROMCAPTURE` on Windows (`win32_window.cpp`) and `sharingType = .none` on macOS (`MainFlutterWindow.swift`). While the app is inactive on iOS and Android, `app.dart` covers it, and on iOS `SceneDelegate.swift` puts up a cover before the system takes its snapshot. |
| [Passphrase fields](../guide/security.md#passphrase-fields) | `PassphraseField` (`shared/widgets/passphrase/`) for every passphrase and password, and `NewPassphraseFields`, which submit only with their button. `web/no-autofill.js`, and the content security policy in `web/index.html`. |
| [Imports](../guide/security.md#imports-and-logs) | `parseAccountFile` (`logic/import/account_file.dart`) caps a file at 8 MiB and `maxImportAccounts` (1,000) accounts. Each reader bounds the key derivation costs and key slots its file sets, and derives keys through `deriveKeyInBackground`. |
| [Network time](../guide/security.md#network-time) | `TimeSync` (`services/time/time_sync.dart`) reads the system's network time first, and asks cloudflare.com only when there is none: at start, then at most once an hour. No other code makes a request, and the Android manifest leaves out ML Kit's usage reporting (`TransportBackendDiscovery`). |
| Errors and logs | Every failure the user sees is an `AppError` (`models/app_error.dart`) with a fixed message, so none can carry a passphrase, a setup key, a code or decrypted data. Nothing logs them. |

## What it does not protect against

- **A weak or shared passphrase.** Argon2id slows guessing; it can't stop a passphrase someone already knows or can guess quickly.
- **A compromised device.** Malware with control of the device can read the screen, the keyboard or the app's memory while it is unlocked.
- **Memory while unlocked.** The decrypted vaults stay in memory until the app locks. The key is overwritten on lock, but Dart strings, such as the typed passphrase and decrypted JSON, can't be wiped and remain until the runtime reuses that memory.
- **Copies outside the app.** A plain export file from another app, a screenshot on a platform that allows one, or a code read aloud are beyond the app's reach.
- **Losing the passphrase.** There is no recovery. Without it, neither the vaults nor any backup opens.
