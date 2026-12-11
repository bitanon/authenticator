# Formats

What the app stores, what a backup file holds and how both are sealed. [Architecture](architecture.md) says where the code lives. The [security guide](../guide/security.md) explains what this protects, and [backup and restore](../guide/backup-restore.md) how backups merge.

## The sealed envelope

Every vault, and every backup, is sealed in one kind of envelope (`vault/crypto/vault_crypto.dart`):

```
bitanon.1.<id>.<salt>.<body>
```

- `bitanon.1.` names the envelope and its version.
- `<id>` is `vaults` for the app's stored data, or `backup` for a backup file.
- `<salt>` is 16 random bytes in padded base64url, 24 characters.
- `<body>` is base64url of a 12-byte random nonce, the ciphertext and a 16-byte tag: AES-256-GCM under the derived key.
- The header, everything up to and including the dot before the body, is the associated data, so the ID or the salt can't be changed without breaking the tag.
- An envelope is at most 64 MiB.

The header can be read without the key, to find the salt and refuse the wrong kind of file early. Its ID is trustworthy only once the envelope opens.

**Why two IDs:** a backup is sealed under the app's own key and salt, so it opens with the passphrase. The authenticated ID is what keeps a backup from loading as the app's data, and the app's data from restoring as a backup.

## Key derivation

- Argon2id with 64 MiB of memory, 3 passes and 1 lane, giving a 32-byte key (`vault/crypto/derive_vault_key.dart`).
- The passphrase is put in Unicode NFC with `unorm_dart`, then encoded as UTF-8. **Why:** the same accented letter arrives composed or decomposed depending on the keyboard and platform, and a passphrase must open its vaults on any device.
- A new salt is made when the passphrase is set and each time it changes. A first-run restore keeps the backup's key and salt, so the device that saved the backup and the devices restored from it open each other's backups without a prompt, until one changes its passphrase.
- Each save seals the vaults again under the same key, with a new nonce.

Slow derivation runs through `deriveKeyInBackground` (`utils/kdf/`): in an isolate on native platforms, and in the web worker `web/kdf-worker.js`, built from `tool/kdf_worker.dart`. `utils/kdf/key_derivation.dart` stays free of Flutter, since the worker compiles it. The worker also runs the scrypt and PBKDF2 of encrypted Aegis and 2FAS imports. Rebuild it after any change to the key derivation:

```sh
dart compile js -O2 tool/kdf_worker.dart -o web/kdf-worker.js
```

## The stored revision

The app stores one JSON document, the revision (`vault/storage/vault_revision.dart`):

```json
{
  "version": 1,
  "revision": 12,
  "settings": {"theme": "system", "lockAfter": 120, "lockOnLeave": false, "backupReminder": true},
  "lock": {"biometric": false, "wrongTries": null, "waitUntil": null},
  "backup": {"savedAt": null, "dismissedAt": null},
  "data": "bitanon.1.vaults.<salt>.<body>"
}
```

- `revision` counts up by one with each save. Storage accepts only the direct successor of the stored revision and throws `AppError.staleRevision` otherwise, so a second window or a late write never overwrites a newer revision.
- `settings`: the theme (`system`, `light` or `dark`), **Auto-lock** in seconds (30, 60, 120 or 300), **Lock when leaving the app** and **Backup reminder**.
- `lock`: whether biometric unlock is on, and the wrong-passphrase count with the end of its wait. **Why stored:** a restart doesn't end the wait.
- `backup`: when the last backup was saved and when its reminder was dismissed. **Why outside the seal:** recording a backup saves a small change instead of sealing every vault again, and a backup still counts when the app locked while its file was being saved. The marks say when, never what.
- `data`: the sealed vaults, an envelope with the ID `vaults`, or null until a passphrase is set. A revision whose `data` is any other kind of envelope is refused.
- Times are epoch milliseconds.

Only `settings`, `lock` and `backup` are stored unencrypted, and each reads leniently: anything missing or unknown takes its default. Vault names, colors and dates are sealed with the accounts. **Why:** a locked app shows nothing about the vaults, not even how many there are, while the theme, auto-lock and the wait still work.

**Why settings live in the revision:** one storage path to secure, with no separate preferences store.

The cached biometric key is not in the revision. `vault/storage/secure_key_store.dart` keeps it in the system keystore or keychain, which releases it only after a biometric check. The passphrase is never stored.

## The sealed vaults

The envelope in `data` holds (`vault/storage/vault_codec.dart`):

```json
{"version": 1, "vaults": [], "changedAt": 1700000000000}
```

`changedAt` is when an account or the passphrase last changed, or null. The backup reminder compares it with the backup marks.

### A vault

```json
{
  "id": "vault-1",
  "name": "Personal",
  "createdAt": 1700000000000,
  "archivedAt": null,
  "color": null,
  "accounts": [],
  "deleted": [],
  "archived": []
}
```

- `id`: 1 to 64 characters of `a` to `z`, `0` to `9` and `-`, unique among the vaults.
- `archivedAt`: when the vault moved to **Archived vaults**, or null while it is in use.
- `color`: a place in the vault palette, or null for the color its ID picks.
- `accounts`: the accounts in use.
- `deleted`: the deletion records. Archiving an account or moving it out of the vault adds one, and **Delete forever** keeps it. Restoring the account, adding it again, or copying or moving it back in clears it. Each is the SHA-256, in hex, of the JSON array of the account's kind, setup key bytes in base64, algorithm, digits and period (0 for HOTP). A merge never brings back an account with a record. The rules are in [backup and restore](../guide/backup-restore.md).
- `archived`: **Archived accounts**, each an object with `account` (an account as below) and `archivedAt`.

Account IDs are unique within `accounts`, and within `archived`. There are at most 128 vaults.

### An account

| Field | Holds |
| --- | --- |
| `id` | 64 lower-case hex digits: the SHA-256 of the setup QR content, so scanning the same code twice gives the same account |
| `issuer`, `label` | The names shown |
| `secret` | The setup key in base32, upper case, with no spaces or padding |
| `color` | A 32-bit ARGB color |
| `kind` | `totp`, `hotp` or `steam` |
| `algorithm` | `SHA-1`, `SHA-256` or `SHA-512`. Steam uses `SHA-1` |
| `digits` | 6, 7 or 8. Steam uses 5 |
| `period` | Seconds per code, 1 to 86400. HOTP and Steam keep 30 |
| `counter` | The HOTP counter, up to 2^53 minus 1. 0 for the other kinds |
| `pinned` | Whether the account is listed first |
| `updatedAt` | The last edit, in epoch milliseconds. A merge keeps the newer copy |

Every field is required.

### Reading and writing

- Reading refuses the whole document with `AppError.unsupportedFile` when any part is malformed, so damaged or forged data never opens partly.
- Writing decodes its own result first, so a save never writes vaults that can't be opened again.

## The backup file

- **Name:** `bitanon-backup-<time>.anon`, where `<time>` is the save time in seconds since the epoch, in hexadecimal.
- **Envelope:** the ID `backup`, sealed under the app's key and salt, so it opens with the passphrase the app had when it was saved.
- **Payload:** `{"version": 1, "vaults": [...]}`, with every vault in the shape above, archived vaults included (`vault/storage/backup_bundle.dart`).
- **Checked:** each backup is opened and decoded again before the app asks where to save it.
- **Picked:** a file must end in `.anon` and hold a `backup` envelope. Both are checked before anything is asked.
- **Older passphrase:** a backup saved under an earlier passphrase has a different salt, so its key is derived from the file. That check is against the file, not the app, so a wrong guess adds no wrong-passphrase wait.

**Why one file under the app's key:** one kind of file to keep safe and one passphrase to remember, with no backup password.

## Where the revision is kept

**Native platforms** keep two copies, `vaults.json` and `vaults.copy.json`, in a `bitanon` folder in the app support directory.
- Each save writes `<name>.pending` and renames it over the old file, first the main file and then the copy, under a file lock (`vaults.lock`) shared by every window.
- Loading reads the main file, then the copy when the main file is missing or unreadable.
- When neither reads, loading throws `AppError.storageDamaged`, and the app offers **Set aside and start over**, which renames both to `unreadable-<milliseconds>-<name>`.

**Why:** a write cut short leaves the other copy whole, and renaming rather than deleting keeps the files for recovery by hand. Never delete stored vaults in code.

`path_provider` finds the app support directory from names in each platform's project. Changing one after a release moves the data, so it needs a migration.

| Platform | The `bitanon` folder | Named by |
| --- | --- | --- |
| Android | `files/bitanon` in the app's private storage | The application ID |
| iOS | `Library/Application Support/bitanon` in the app's container | The bundle ID |
| macOS | `~/Library/Containers/dev.bitanon.authenticator/Data/Library/Application Support/dev.bitanon.authenticator/bitanon` | The bundle ID |
| Windows | `%APPDATA%\Bitanon\Authenticator\bitanon` | `CompanyName` and `ProductName` in `windows/runner/Runner.rc` |
| Linux | `~/.local/share/dev.bitanon.authenticator/bitanon` | `APPLICATION_ID` in `linux/CMakeLists.txt` |

System backups copy these folders: iCloud and computer backups on iOS, Time Machine on macOS, roaming profiles on Windows (the folder is under Roaming), and home folder backups on Linux. Android turns its cloud backup off ([security](../guide/security.md#storage)).

**The web** keeps the revision in IndexedDB: the database `bitanon`, the object store `vaults` and the key `revision`. One transaction reads the stored revision and writes its successor. Set aside moves it to the key `unreadable-<milliseconds>`. The app asks the browser once per visit to keep the site's storage.

## Versions and migrations

The stored revision, the sealed vaults and the backup each carry `"version": 1`, and the envelope's version is the `1` in `bitanon.1.`. Nothing reads older data.

An older build that meets a higher version, in any of the three or as `bitanon.<n>.`, throws `AppError.newerVersion`, which asks for an update, instead of `unsupportedFile`. Loading stops at the first newer copy without trying the other, and the startup screen offers no **Set aside and start over**, so a newer build's data is never renamed or saved over.

- Until the first release, formats may change freely.
- After it, any change to a stored format bumps its version and adds a migration with tests. **Why:** vaults on devices and backups people keep must open in every later build.
- Changing the key derivation, such as its normalization or its parameters, changes every key, so it is a format change too.

## Known answers

`test/fixtures/formats/vaults.txt` (a `vaults` envelope) and `test/fixtures/formats/backup.anon` were sealed outside Dart, with Python's argon2-cffi and cryptography. `test/support/known_answers.dart` pins the passphrase, salt, key, nonce and contents they hold. When a format changes, regenerate them outside Dart too.

**Why:** a round trip passes whatever the format is. A known answer computed elsewhere fails when the app's side changes alone.

`test/vault/storage/formats_fuzz_test.dart` feeds damaged copies of every stored format (`test/support/mutations.dart`). Each must read or throw an `AppError`, never anything else.
