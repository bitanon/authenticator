# Working on Bitanon Authenticator

Docs: the [guide](docs/guide/) for people using the app, and the [develop docs](docs/develop/) for the code: [architecture](docs/develop/architecture.md), [vault security](docs/develop/vault-security.md), [formats](docs/develop/formats.md), [building](docs/develop/building.md) and [releasing](docs/develop/releasing.md). Keep the guide true when behavior changes, and the develop docs when code moves.

## Layout

`lib/` is organized by kind. [Architecture](docs/develop/architecture.md) says what goes where; follow it.

```
app/       composition root (app.dart); shell/: layouts, page map (shell_pages.dart), palette list
screens/   one folder per screen, entry file named after it (settings/settings_screen.dart); UI only
shared/    UI for two or more screens: theme/, widgets/, prompts/, actions, icons, forms, layout, overlays
logic/     state/ (AppController, AppScope, ShellState, AppPage, RestoreSession), accounts/, import/
vault/     rules/, crypto/, storage/, session/, actions/
services/  platform and network wrappers: time/, clipboard, picked files, QR images, biometrics, links
utils/     plain helpers: kdf/, format.dart, ticker, match ranking, protobuf
models/    data types only; they import nothing else in lib
```

- Imports run one way: models, utils, services, vault, logic, shared, screens, app. Screens and shared take only `vault/rules` from `vault`, never import `app`, and a screen never imports another screen folder: it opens one with an `AppPage`.
- Screens and shared keep UI state, choose what to show, open pages and prompts, and run one action. They compute nothing the app relies on, hold no key material or auto-lock hold, and call no plugin.
- Plugins are imported only in `services`, `vault`, `main.dart` and `screens/scan/scanner_view.dart`.
- Aim for files under 250 lines; the consistency guard fails a Dart file over 300. Split off a self-contained part (pane, section, row, dialog, form) next to it; a screen with several parts gets a folder. Keep build methods under about 60 lines and other functions under about 40; extract a private widget class, not a `_buildX` method.
- Add an abstraction only on its second use, and a plain function when there is no state. Import each file directly: no barrel files. Add no package without a strong reason, and check `flutter pub outdated` advisories when one changes.

## App structure

- UI reaches the app through `AppScope.appOf(context)`, the `AppController` that composes the store, the session and the actions and rebuilds its readers on any change, and `AppScope.shellOf(context)`, the `ShellState` with the chosen vault, the chosen account and the open pages.
- Open a page with `shell.open(const AppPage.settings())`; `app/shell/shell_pages.dart` maps each page to its screen. A lock closes the account and the pages but keeps the vault.
- Account actions name their vault: read it with `shownVaultId(context)`.
- Layouts follow `context.windowSize`: compact under 700 px, medium to 1099 px, expanded from 1100 px.
- Data and logic throw `AppError` (`models/app_error.dart`), one user-facing message per case. Anything else shows one generic message.

## UI

- Read design tokens with `context.theme`. `AppTheme.material` styles the stock widgets, so use FilledButton, OutlinedButton, TextButton, TextField, SegmentedButton, ListTile and AlertDialog directly.
- Icons: `AppIcon` in `shared/app_icons.dart`, one value per meaning. Spacing, corners, icon sizes and timing: `Space`, `Radii`, `IconSizes` and `Motion` in `shared/theme/tokens.dart`; multiples are fine. Colors: `context.theme`, or `FixedColors` for the few that never change.
- Define each action once in `AppActions` (`shared/actions.dart`) as an `AppAction` (label, icon, optional shortcut). Buttons, menus, tooltips, shortcuts and the command palette read it.
- Helpers: `BackPage` for pushed screens, `showAdaptive` for prompts (a sheet on phones, a dialog wider), `ChoiceField` for a labelled segmented choice, `confirm` for yes or no questions (`destructive: true` when it can't be undone), `showSnack` for messages, `runAction` to report a failure, `AppForm` and `SubmitButton` for forms, `BusyButton` for a slow action outside a form, `EmptyState` for empty lists, and `utils/format.dart` for counts, times and countdowns.
- Accessibility: every control has a label, codes are read digit by digit, text works at 200% and focus is always visible. `Semantics(header: true)` needs `container: true`, or it merges with its neighbours.

## Wording

- One **passphrase** opens every vault and every backup made under it; an import file has a **password**. Say **account**, not entry or token, and **code**, not OTP.
- **Archive** moves an account to its vault's **Archived accounts**, with Undo; **Archive vault** moves a vault to **Archived vaults**. Both stay encrypted and in backups until **Restore** or **Delete forever**. Archived accounts also has **Delete all forever**; Archived vaults opens only from Settings.
- Name buttons after their action, in sentence case; never OK, Yes or Submit. Messages read like "GitHub copied", "GitHub archived" with Undo, or "Backup checked and saved". An error says what happened and what to do next, with no codes and no secrets.

## Security rules

[Vault security](docs/develop/vault-security.md) explains the design.

- Only the settings, the lock state (biometric flag and wrong-passphrase wait) and the backup marks are stored unencrypted. Every vault, its name and dates included, is sealed in one envelope: ID `vaults` for the app's data, `backup` for a backup file.
- Route vault changes through the write queue (`withSession`), one revision each. Check passphrases through `VaultCredentials` (`checkPassphrase` to unlock, `confirm` while unlocked), so the wait applies everywhere. The one exception is a backup saved under another key: `RestoreActions.openWithPassphrase` checks it against the file, with no wait. Only `BiometricKey` reads, checks, replaces or forgets the cached key. Turning biometric unlock off and Change passphrase ask for the passphrase only.
- Never generate a passphrase. Type passphrases and passwords only in `PassphraseField`, and never use an `AutofillGroup`. A form that sets one submits only with its button (`NewPassphraseFields`).
- Copy codes and setup keys only with `copyText`. Codes read the time from `CodeTime.now()`, never `DateTime.now()`. Make no network request besides the time check in `TimeSync`, and keep ML Kit's usage reporting removed from the Android manifest.
- Keep passphrases, setup keys, codes and decrypted data out of logs and error messages.
- Never delete stored vaults in code: only Delete forever and Delete all forever remove data, and they and Archive vault ask for confirmation only. Archive asks nothing; both archives offer Undo. Backups include archived vaults and accounts.
- A merge never brings back accounts archived or deleted here. Update [backup and restore](docs/guide/backup-restore.md) when restore or merge behavior changes.
- Stored formats are at version 1, and nothing reads older data. Until the first release they may change freely; after it, a change bumps the version and adds a migration with tests. Test formats against pinned known answers computed outside Dart (`test/fixtures/formats`, `test/support/known_answers.dart`).
- Passphrases are normalized to NFC before key derivation, which runs through `deriveKeyInBackground`. Rebuild the web worker with `dart compile js -O2 tool/kdf_worker.dart -o web/kdf-worker.js` after changing `tool/kdf_worker.dart` or `utils/kdf/key_derivation.dart`.
- Change the version only with `dart run tool/bump_version.dart`.

**A new import format:** a reader in its own file under `logic/import/`, detected in `parseAccountFile`. Read only the authenticator fields, build accounts with `OtpAuth.createAccount` and stop at `maxImportAccounts`. For an encrypted variant, throw `AppError.needsPassword` without a password, map AES-GCM failures to `AppError.wrongCredential`, bound every cost and the number of key slots the file sets, and derive through `deriveKeyInBackground`. Add a sample under `test/fixtures/import/` with a test against values computed outside Dart and a fuzz entry, and name the format in the Import from a file option and in [getting started](docs/guide/getting-started.md).

## Plain text

No file or commit message may hold an em dash, an en dash, a zero-width character, a byte order mark or a non-breaking space; use commas, colons, parentheses, full stops, or "to" for ranges. Add no AI attribution: no Co-Authored-By or "Generated with" lines. The consistency guard checks every file.

## Pitfalls

- dart2js truncates bit operators to 32 bits: use `%` and `~/` for 64-bit counters and varints.
- A method that returns a Future and validates its input must be `async`, or it throws before returning the Future.
- `VaultCrypto.open` returns the key it was given: copy a key before handing it to a second session, or wiping one wipes both.
- A lock wipes the session's key: copy it before any wait (`withKeyCopy`), and call `session.ensure(open)` after each await inside `withSession`.
- A `setState` callback must not return a Future: `setState(() { _loading = loading; })`, not `setState(() => _loading = load())`.
- A floating snackbar clears a floating action button only when both belong to the same root `Scaffold`: pass the button to `AppScaffold`.
- On the web, the CSP needs `blob:` in `connect-src` for the file picker to read files.
- Delete a tracked file with `rm`, never `git rm --cached`.

## Verification

Use Flutter 3.50 or later with Dart 3.14 or later. `dart run tool/verify.dart` runs pub get, the format check (`--fix` formats instead), analyze, the consistency guard and the tests, stopping at the first failure. `git config core.hooksPath .githooks` runs the quick checks before each commit.

- `test/` mirrors `lib/`: `lib/x/y.dart` is tested in `test/x/y_test.dart`. A fuzz test sits beside its format's tests as `*_fuzz_test.dart`, with damaged inputs from `test/support/mutations.dart`. Widget tests use `test/support/widget_harness.dart`, which runs storage and key derivation on the real clock at phone, tablet and desktop widths.
- Check the web build in a browser as [building](docs/develop/building.md#check-in-a-browser) says. To cut a release, follow [releasing](docs/develop/releasing.md), and ask before each step that pushes, tags or publishes.
- Brand images come from the shared `brand-assets` skill (the `bitanon-brand` plugin of [agent-skills](https://github.com/bitanon/agent-skills), enabled in `.claude/settings.json`), with this repository's notes in `.claude/brand-assets-notes.md`.
- Security audits follow the shared `security-audit` skill (`plugins/dart/skills/security-audit/SKILL.md` in [agent-skills](https://github.com/bitanon/agent-skills), or `../agent-skills`), with this repository's notes in `.claude/security-audit-notes.md`.
