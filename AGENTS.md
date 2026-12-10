# Working on Bitanon Authenticator

[Features](docs/features.md) lists what the app does, [restore and trash](docs/restore.md) explains restore, merge and deletion, and [decisions](docs/decisions.md) records why. Keep all three true when behavior changes.

## Project layout

- `lib/app/` wires startup, lifecycle, the shell and navigation, the app's actions (`app_actions.dart`), `AppController` and the version (`app_version.dart`).
- `lib/vault/` owns everything the app stores and every change to it, by job. It imports no feature.
  - `model/`: vaults, accounts, settings, the lock state, the backup marks, the merge rules and the rules a setup key must meet (`otp_rules.dart`).
  - `crypto/`: key derivation and the sealed envelope.
  - `storage/`: the vault codec, the stored revision, `VaultStore`, the repositories, the cached key store and the `.anon` backup format.
  - `session/`: unlock, lock, the wrong-passphrase wait, auto-lock and the cached biometric key.
  - `actions/`: the changes to vaults, accounts, the passphrase and biometric unlock, backups and restore.
- `lib/features/accounts/` owns the code engine (`otp.dart`), network time, account setup, scanning, file import, export and account details.
- `lib/features/vault/` owns the vault screens, trash included.
- `lib/features/unlock/` owns the first-run and unlock screens and the passphrase fields.
- `lib/features/backup/` owns the file picker, the backup screens and the restore wizard.
- `lib/features/settings/` owns the settings screen and its sections.
- `lib/shared/` holds the theme, layout, icons, actions, overlays, forms, formatting and reusable widgets. Keep it independent of the app and the features.

Put what is stored, how it is sealed and the actions that change it in `lib/vault`. Put screens, and the rules only they use, in the feature that owns them, in `presentation`, `application`, `domain` and `data` folders. Domain rules stay independent of screens, navigation and storage.

**Keep it short and simple.**
- Aim for files under 250 lines. The consistency guard fails any Dart file over 300 lines.
- When a file grows, split off a self-contained part (a pane, a section, a row, a dialog or a form) into its own file next to it. A screen with several parts gets a folder.
- Keep build methods under about 60 lines and other functions under about 40. Extract a small private widget class rather than a `_buildX` method.
- Add an abstraction only once it has a second use. Prefer a plain function when there is no state. Import each file directly; no barrel files.
- Add no package without a strong reason. Check `flutter pub outdated` advisories when one changes.

## App structure

- `AppController` composes `VaultStore` (the revision and the write queue), `SessionController` (unlock, lock, the wrong-passphrase wait through `VaultCredentials`, the access re-check, auto-lock and the cached key through `BiometricKey`), `PassphraseActions` (first run, Change passphrase and biometric unlock), `VaultActions`, `AccountActions`, `BackupActions` and `RestoreActions`. Screens reach them with `AppScope.appOf(context)`, which rebuilds them on any change.
- The data and application layers throw `AppError` from `shared/errors.dart`. Each case is one user-facing message. Anything else shows one generic message.
- The app has one passphrase, and unlocking opens every vault. `ShellState` (`AppScope.shellOf(context)`) holds the selected vault, the selected account and the open pages; a lock closes the account and pages but keeps the selected vault. Account actions name their vault: read it with `shownVaultId(context)`. The shell picks a layout from `context.windowSize`: compact under 700 px, medium to 1099 px, expanded from 1100 px.

## UI conventions

- Read design tokens with `context.theme`. `AppTheme.material` styles the stock Material widgets, so use FilledButton, OutlinedButton, TextButton, TextField, SegmentedButton, ListTile and AlertDialog directly rather than wrapping them.
- Icons come from `AppIcon` in `shared/app_icons.dart`, one value per meaning. Spacing, corners, icon sizes and timing come from `Space`, `Radii`, `IconSizes` and `Motion` in `shared/theme/tokens.dart`. Multiples of a token are fine. Colors come from `context.theme`; the few that never change with the theme are `FixedColors`.
- Define each action once in `app/app_actions.dart` as an `AppAction` (label, icon, optional shortcut). Header buttons, menus, tooltips, shortcuts and the command palette all read it.
- Use the shared helpers: `BackPage` for pushed screens, `showAdaptive` for prompts (a sheet on phones, a dialog on wider screens), `ChoiceField` for a labelled segmented choice, `confirm` for yes or no questions (`destructive: true` for anything that can't be undone), `showSnack` for messages, `runAction` to report a failed action, `AppForm` with `SubmitButton` or `BusyButton` for forms and slow actions, `EmptyState` for empty lists, and `shared/format.dart` for counts, times and countdowns.
- Accessibility: every control has a label, codes are read digit by digit, text works at 200% size and focus is always visible. A `Semantics(header: true)` needs `container: true`, or it merges with its neighbours.

## Wording

- The app has one **passphrase**, which opens every vault and every backup made under it; an import file has a **password**. Say **account**, not entry or token, and **code**, not OTP.
- The account trash is **Trash**. **Delete** moves an account to it. A vault is never deleted in one step: **Archive vault** moves it to **Archived vaults**. **Delete forever** and **Empty trash** remove for good. Archived vaults has no Empty and opens only from Settings.
- Name buttons after their action, in sentence case. Never OK, Yes or Submit.
- Messages read like "GitHub copied", "GitHub moved to Trash" with Undo, or "Backup checked and saved".
- An error says what happened and what to do next, with no codes and no secrets.

## Vaults, accounts and formats

- Every vault, its name and dates included, is sealed in one envelope: an Argon2id key and AES-256-GCM, with the envelope ID `vaults` for the app's data and `backup` for a backup file, so neither opens as the other. Only the settings, the lock state (biometric flag and wrong-passphrase wait) and the backup marks (when the last backup was saved and when its reminder was dismissed) are stored unencrypted. Passphrases are normalized to NFC (`unorm_dart`) before key derivation, so the same passphrase typed on any keyboard opens the vaults. Slow key derivation runs through `deriveKeyInBackground` (`shared/key_derivation.dart`), which the web runs in `web/kdf-worker.js`; rebuild it with `dart compile js -O2 tool/kdf_worker.dart -o web/kdf-worker.js` after changing `key_derivation.dart` or `derive_vault_key.dart`.
- The stored revision, the sealed vault data and the backup are all at version 1, and nothing reads older data. Until the first release, formats may change freely. After it, any change to a stored format bumps its version and adds a migration with tests. Test formats against pinned known answers computed outside Dart, not only round trips (`test/fixtures/formats`, `test/support/known_answers.dart`).
- Keep passphrases, setup keys, codes and decrypted payloads out of logs and error messages.
- Route vault changes through the write queue and save each as one revision. Check the passphrase through `VaultCredentials` (`checkPassphrase` to unlock, `confirm` while unlocked, which compares keys without opening the vaults again), so the wrong-passphrase wait applies everywhere. The wait is kept in the stored lock state, so it outlasts a restart. A backup saved under an older passphrase is checked against the file instead, which adds no wait.
- Native storage keeps two copies, `vaults.json` and `vaults.copy.json`, each written to a `.pending` file and renamed. When neither reads, loading throws `AppError.storageDamaged` and the app offers Set aside and start over, which renames them to `unreadable-*`. Never delete stored vaults in code.
- Copy codes and setup keys only with `copyText`, which keeps them out of clipboard history where the platform allows and clears them after 30 seconds. Each runner implements its `copySensitive` channel.
- Never generate a passphrase. The user always types their own.
- Type passphrases and passwords only in `PassphraseField`, which keeps password managers, autofill, keyboard learning and the clipboard out. Never wrap a form in an `AutofillGroup`. A form that sets a new passphrase or password submits only with its button, never with Enter (`NewPassphraseFields` does this). `web/no-autofill.js` asks browser extensions to skip every field.
- Nothing is deleted automatically. A deleted account goes to its vault's Trash and an archived vault to Archived vaults; only Delete forever or Empty trash removes data. Archive vault, Delete forever and Empty trash ask only for confirmation. Backups include archived vaults.
- There is one cached biometric key for the app, and only `BiometricKey` reads, checks, replaces or forgets it. The unlock screen and the access re-check offer **Use biometrics** (`BiometricOption`) while biometric unlock is on. Turning biometric unlock off and Change passphrase ask for the passphrase only.
- A merge never brings back deleted accounts; Add and Add as copy restore a vault as the backup held it, archived or not. On first run, the passphrase that opens a backup becomes the app's. Accounts merge by ID, the newer edit wins and a tie keeps this device's copy. Update [restore and trash](docs/restore.md) when restore or merge behavior changes.
- Codes read the time from `CodeTime.now()`, never `DateTime.now()`, so they follow network time and a device clock changed while the app runs. `TimeSync` measures the offset; it asks cloudflare.com only when the system has no network time, at most once an hour. Add no other request to another site.
- Change the version only with `dart run tool/bump_version.dart`, which keeps `appVersion` (`lib/app/app_version.dart`) in step with `pubspec.yaml`. The consistency guard and the release job check both.

To add an import format, follow the `add-import-format` skill in `.claude/skills`: put its reader in its own file under `accounts/domain/import/`, detect it in `parseAccountFile`, throw `AppError.needsPassword` and `AppError.wrongCredential` for an encrypted variant, bound every cost the file controls, run slow key derivation through `deriveKeyInBackground`, and read only the authenticator fields. Add a sample under `test/fixtures/import/` with a test and a fuzz entry, then name the format in the Import from a file option and in [features](docs/features.md).

## Plain text

No file or commit message may hold an em dash, an en dash, a zero-width character, a byte order mark or a non-breaking space. Use commas, colons, parentheses, full stops or "to" for ranges. Add no AI attribution anywhere: no Co-Authored-By or "Generated with" lines. The consistency guard checks the characters in every tracked file and in `.claude/skills`.

## Pitfalls

- dart2js truncates bit operators to 32 bits. Use `%` and `~/` for 64-bit counters and varints.
- A method that returns a Future and validates its input must be `async`, or it throws before returning the Future.
- `VaultCrypto.open` returns the key it was given. Copy a key before handing it to a second session, or wiping one wipes both.
- A lock wipes the open session's key. Copy it before a wait such as a biometric prompt (`withKeyCopy` copies it and wipes the copy after), and after each await inside `withSession` call `session.ensure(open)` before using the session again.
- A `setState` callback must not return a Future: write `setState(() { _loading = loading; })`, not `setState(() => _loading = load())`.
- A floating snackbar keeps clear of a floating action button only when both belong to the same root `Scaffold`, so pages pass their button to `AppScaffold`.
- On the web, the CSP needs `blob:` in `connect-src` for the file picker to read files.
- Delete a tracked file with `rm`, never `git rm --cached`, which stages the deletion in the index.

## Verification

Use Flutter 3.50 or later with Dart 3.14 or later. Run:

```sh
dart run tool/verify.dart
```

It runs `flutter pub get`, the format check (`--fix` formats instead), `flutter analyze`, the consistency guard and `flutter test`, and stops at the first failure. `git config core.hooksPath .githooks` runs the quick checks before each commit.

The tests under `test/` mirror `lib/`. Unit tests cover code vectors, formats, imports, restore, and the trash and deletion rules; fuzz tests feed damaged copies of every import and stored format (`test/support/mutations.dart`). Widget tests use `test/support/widget_harness.dart`, which runs storage and key derivation on the real clock and pumps screens at phone, tablet and desktop widths. For the web build, follow the `web-check` skill; CI builds it too. Use [platform setup](SETUP.md) for signed builds and platform smoke checks, and the `release-checklist` skill to cut a release.
