# Architecture

How the code in `lib/` is laid out, what each folder may import and where new code goes. [Formats](formats.md) covers what is stored and how it is sealed, [vault security](vault-security.md) how the key and the session are kept safe, and [building](building.md) the toolchain and checks. Style rules, such as file length, are in [AGENTS.md](../../AGENTS.md).

Update this file in the same change as any move, new folder or new screen.

## The layout

The code is organized by kind, not by feature.

```
lib/
  main.dart   starts plugins and runs the app
  app/        composition root (app.dart) and shell/ (layouts, page map, palette list)
  screens/    one folder per screen, UI only
  shared/     UI used by two or more screens: theme/, widgets/, prompts/
  logic/      business logic and state: state/, accounts/, import/
  vault/      vault management: rules/, crypto/, storage/, session/, actions/
  services/   platform and network wrappers: time/, clipboard, files, QR images, biometrics, links
  utils/      plain helpers: kdf/, format, ticker, fuzzy matching, protobuf
  models/     data types only
```

**Why:** a folder per kind of code makes each rule below one line long. Screens can't reach into each other, state never depends on widgets, and every rule the app relies on sits where a unit test can reach it without pumping a screen.

### What each folder holds

- **`main.dart`** prepares the secure key store and the web scanner, adds the font licenses, starts the ticker and runs the app.
- **`app/`**: `app.dart` builds `AppController` and `ShellState`, follows the app lifecycle, runs the auto-lock clock and covers the app in the app switcher. Its home is `StartupScreen`. `shell/` holds the shell (shortcuts and the command palette's list), the compact, medium, expanded and locked layouts, `shell_pages.dart` (the screen for each page) and `settings_commands.dart` (the Settings commands in the palette).
- **`screens/`**: one folder per screen. See [screens](#screens).
- **`shared/`**:
  - `theme/`: the theme, page transitions and the design tokens.
  - `widgets/`: reusable widgets, with `passphrase/` for `PassphraseField`, `NewPassphraseFields`, the passphrase feedback, `BiometricSwitch` and `BiometricOption`.
  - `prompts/`: prompts that more than one screen opens. See [shared prompts](#shared-prompts).
  - At the top: actions, icons, the command palette, copying, forms, layout and overlays.
- **`logic/`**:
  - `state/`: `AppController`, `AppScope`, `ShellState`, `AppPage` and `RestoreSession`.
  - `accounts/`: the code engine (`otp.dart`), setup links (`otpauth.dart`), Google Authenticator transfers (`ga_migration.dart`), account search (`account_search.dart`) and the export choice (`export_codes.dart`).
  - `import/`: one reader per import format, detected in `account_file.dart`, plus what a scanned code holds (`qr_content.dart`) and how found accounts are marked for review (`import_marks.dart`).
- **`vault/`**:
  - `rules/`: checks on user input and decisions about vault data: account and vault names, the passphrase rule, merging and the restore choices.
  - `crypto/`: key derivation and the sealed envelope.
  - `storage/`: the stored revision, the vault codec, `VaultStore` and its write queue, the native and web repositories, the cached key store and the `.anon` backup.
  - `session/`: unlock, lock, the passphrase check and its wait (`VaultCredentials`), auto-lock, the cached biometric key (`BiometricKey`) and the access re-check (`AccessCheck`).
  - `actions/`: changes to vaults, accounts, the passphrase and biometric unlock, backups and restore.
- **`services/`**: `time/` (`CodeTime`, network time and `TimeSync`), the clipboard, picked files, QR codes in images, biometrics and opening links.
- **`utils/`**: `kdf/` (key derivation and running it off the UI thread), `format.dart`, the app ticker, match ranking and protobuf reading and writing.
- **`models/`**: accounts, account credentials and their fingerprints (`account_credential.dart`), the setup key limits (`OtpRules`), settings, backup marks, the lock state, vault records, vault data, `AppError` and the account palette.

## Import rules

| Folder | May import |
| --- | --- |
| models | nothing in lib |
| utils | models |
| services | models, utils |
| vault | models, utils, services |
| logic | models, utils, services, vault |
| shared | models, utils, services, logic, vault/rules |
| screens | models, utils, services, logic, shared, vault/rules |
| app, main.dart | anything, but from screens only each screen's entry file |

```mermaid
flowchart TB
  app["app/ and main.dart"] --> screens["screens/"]
  screens --> shared["shared/"]
  shared --> logic["logic/"]
  logic --> vault
  subgraph vault["vault/"]
    rules["rules/"]
    rest["crypto/, storage/,<br/>session/, actions/"]
  end
  vault --> services["services/"]
  services --> utils["utils/"]
  utils --> models["models/"]
  shared -.->|"skip to"| rules
```

- Each folder may import the folders below it in this line. Screens and shared take only `vault/rules` from `vault` (the dotted arrow) and reach the rest through `logic`.
- The order is a straight line, so the folders can't import each other in a cycle. Files inside one folder still may, such as `shell.dart` and its layouts.
- A screen never imports another screen folder or `app`. It opens another screen with an [`AppPage`](#opening-pages). **Why:** screens that import each other can't be moved, tested or removed alone.
- UI reaches the vault only through `AppController` (`AppScope.appOf(context)`) and `vault/rules`. **Why:** every change then goes through the session and the write queue and is saved as one revision, and no screen holds key material.
- Import each file directly. There are no barrel files.

These rules are documented, not checked by a tool. Reviews keep them.

## The UI rule

Screens and shared UI may:
- keep UI state: text controllers, focus, animation, the step or tab showing, a busy flag;
- branch on a value to choose what to show and how to word it;
- open a prompt or a page;
- run one action through `runAction` and show its message.

They may not:
- compute a value the app relies on: filtering, ranking, matching, parsing, encoding, merging, or combining two facts into a rule;
- hold key material or an auto-lock hold;
- call a platform plugin.

That code goes to `logic`, `vault`, `services` or `utils`, and the UI reads the answer. **Why:** a rule inside a screen can only be tested by pumping that screen, and the next screen that needs it copies it.

## How a change flows

Every change the user makes takes the same path, shown here for **Archive** in account details:

```mermaid
sequenceDiagram
  actor User
  participant S as Account details
  participant AC as AppController
  participant A as AccountActions
  participant SC as SessionController
  participant Q as VaultStore
  participant R as VaultRepository
  User->>S: Archive
  S->>A: runAction: app.accountActions.archive(vaultId, id)
  A->>SC: withSession(change)
  SC->>Q: Queue it behind earlier changes
  Q->>SC: Its turn: is the session still the open one?
  SC->>A: Run the change with the open session
  A->>A: Change a copy of the vaults
  A->>SC: save(open, next)
  SC->>SC: Seal every vault
  SC->>Q: commit: revision n+1
  Q->>R: Save
  SC->>AC: changed()
  AC-->>S: notifyListeners: AppScope rebuilds the screen
  S->>User: "GitHub archived", with Undo
```

- The screen runs one action and words the result. It holds no key and decides nothing.
- The action changes a copy of the vaults inside `withSession`, so nothing applies when the app locked meanwhile. [Vault security](vault-security.md#saving) shows the save in detail.
- `AppController` is a `ChangeNotifier`. `AppScope.appOf(context)` subscribes the caller, so every screen that reads the vaults redraws after the save.

## Where new code goes

Ask in order:

1. **Does it draw?** It goes in its screen's folder. When a second screen needs it, it moves to `shared`. A part with several files gets a subfolder inside its screen folder.
2. **Does it hold state or decide something?** It goes in `logic`, or in `vault` when it reads or changes stored vaults. Checks on user input and decisions about vault data go in `vault/rules`, the one part of `vault` that UI may import.
3. **Is it data?** It goes in `models`. A model holds data and the checks that reading stored data needs (the setup key limits, the ID formats and stored times), and imports nothing in lib.
4. **Does it talk to the platform or the network?** It goes in `services`.
5. **Is it a plain helper?** It goes in `utils`.

## Screens

Each screen has a folder under `lib/screens/` with an entry file named after it, such as `settings/settings_screen.dart`. `app/` imports only that file.

| Folder | Shows | Opened by |
| --- | --- | --- |
| `startup` | Loading the stored vaults, then the shell. **Set aside and start over** when they can't be read, and a request to update when a newer version saved them | `app/app.dart`, as the app's home |
| `first_run` | Setting the passphrase, or **Restore from backup** | The locked layout, until a passphrase is set |
| `unlock` | The passphrase field, **Use biometrics** and the wrong-passphrase wait | The locked layout, once a passphrase is set |
| `vault_list` | The vault cards, or the vault rail on wide windows, with **New vault** and each vault's menu | The shell's root page, and its rail from 1100 px |
| `accounts` | One vault's accounts: search, copying, the backup reminder and **Add account** | Choosing a vault (`ShellState.selectVault`) |
| `account_detail` | One account's code, countdown, details and actions, **Move or copy** included | Choosing an account (`ShellState.selectAccount`), beside the list from 700 px |
| `scan` | The camera, and reading a QR code from an image | `AppPage.scan()`, from **Scan a QR code** in the **Add account** sheet and in an empty vault |
| `enter_setup_key` | A form for a setup key typed by hand | `AppPage.enterSetupKey()`, from **Enter a setup key** in the **Add account** sheet and in an empty vault |
| `review` | The accounts found, to choose which to add | `AppPage.review(found, source: ...)`, from Scan, which it replaces, and **Import from a file** |
| `export` | One setup link, or transfer batches, as QR codes | `AppPage.export(accounts)`, from **Export** in account details and **Export accounts** in Settings, after the access re-check |
| `archived_accounts` | The vault's archived accounts, with **Restore**, **Delete forever** and **Delete all forever** | `AppPage.archivedAccounts()`, from **Archived accounts** in Settings and the command palette |
| `archived_vaults` | Archived vaults, with **Restore** and **Delete forever** | `AppPage.archivedVaults()`, from Settings only |
| `restore` | The restore wizard, over `RestoreSession` | `AppPage.restore()`, from first run, Settings and the command palette |
| `settings` | The settings sections: this vault, security, backup, appearance, keyboard and About | `AppPage.settings()`, from the brand bar, the vault rail, its shortcut and the command palette |

## Shared prompts

The prompts in `shared/prompts/`, and the screens that open them:

| Prompt | File | Opened from |
| --- | --- | --- |
| `askPassphrase` | `passphrase_prompt.dart` | Import from a file (the file's password), restore (the passphrase of an older backup), Settings (turning biometric unlock off) |
| `confirmAccess`, the access re-check through `AccessCheck` | `passphrase_prompt.dart` | Account details (**Export**, showing and copying the setup key), Settings (**Export accounts**) |
| `openAddAccount` | `add_account_sheet.dart` | Accounts (**Add account**), the command palette |
| `importAccountFile` | `import_file.dart` | The **Add account** sheet and an empty vault (**Import from a file**) |
| `backUpAllVaults` | `back_up.dart` | The backup reminder in accounts, Settings (**Back up all vaults**, and **Back up** after **Change passphrase**), the command palette |
| `newVault`, `renameVault` | `vault_name_prompt.dart` | Vault list (**New vault**, and **Rename** in a vault's menu), Settings (**Rename**), the command palette |
| `archiveVault` | `archive_vault.dart` | A vault's menu in the vault list, Settings (**Archive vault**) |
| `renameAccount` | `rename_account_prompt.dart` | Account details, review |
| `showRestorableSheet` | `restorable_sheet.dart` | Archived accounts, archived vaults |

A prompt only one screen opens lives in that screen's folder, such as the Move or copy sheet in `account_detail` and the biometric consent prompt in `settings/security`.

## State

- **`AppScope`** (`logic/state/app_scope.dart`) gives the widget tree the `AppController` and the `ShellState`. `AppScope.appOf(context)` and `AppScope.shellOf(context)` rebuild the caller on any change to either. Its selectors are `selectedVault`, `selectedAccount`, `accountOnScreen` and `shownVaultId`, which account actions call inside the action to name their vault.
- **`AppController`** (`logic/state/app_controller.dart`) composes `VaultStore` (the revision and the write queue), `SessionController` (unlock, lock, the wrong-passphrase wait, auto-lock and the cached key), `PassphraseActions`, `VaultActions`, `AccountActions`, `BackupActions` and `RestoreActions`. It answers what screens would otherwise work out, such as `canRestore`, `showBackupReminder`, `biometricSupported` and `biometricReady`, and `checkAccess()` builds an `AccessCheck` bound to the open session.
- **`ShellState`** (`logic/state/shell_state.dart`) holds the chosen vault, the chosen account and the open pages. A lock closes the account and the pages but keeps the chosen vault. `keepVaultIn(activeIds)` drops a chosen vault that is gone or archived.
- **`RestoreSession`** (`logic/state/restore_session.dart`) is the restore wizard's state, a `ChangeNotifier` the restore screen creates and disposes. It wipes the opened key on dispose, wipes a result that arrives after its prompt closed or the screen left, and releases its auto-lock hold.

The shell picks a layout from `context.windowSize` (`shared/layout.dart`): compact under 700 px, medium to 1099 px and expanded from 1100 px.

Data and logic throw `AppError` (`models/app_error.dart`). Each case is one user-facing message, and anything else shows one generic message.

## Opening pages

`AppPage` (`logic/state/app_pages.dart`) is sealed. Its constructors read like an enum, and each page carries the data it needs:

```dart
shell.open(const AppPage.settings());
shell.open(AppPage.export(accounts));
shell.replace<ScanPage>(AppPage.review(found, source: 'From a QR code'));
shell.close<RestorePage>();
```

```mermaid
flowchart LR
  S["A screen"] -->|"shell.open(AppPage.export(accounts))"| SS["ShellState<br/>the open pages"]
  SS -->|"notifies"| L["The layout<br/>app/shell"]
  L -->|"screenFor(page)"| E["ExportScreen"]
```

- `replace<T>` swaps the open page of type `T` for another, as Review replaces Scan, so Back skips it. `close<T>` closes the page of type `T`. Both need the type named.

- `name` is unique among open pages, so opening a page again replaces it. `ofVault` makes a page glow in its vault's color.
- `app/shell/shell_pages.dart` maps each subtype to its screen in one exhaustive switch (`screenFor`), so a page with no screen fails to compile.
- The root, vault and detail pages are the shell's own, not `AppPage` values. Leaving one (`ShellState.left`) clears the vault or account choice.
- A lock closes every page, which drops the data the pages carry, such as found accounts.

**To add a page:** add a constructor and its subtype in `logic/state/app_pages.dart`, then its case in `app/shell/shell_pages.dart`.

**Why:** state names a page and `app` builds it, so `logic` never imports a screen and screens never import each other.

## Where shared things live

- **Actions:** each action is one `AppAction` (label, icon, optional shortcut) in `AppActions`, in `shared/actions.dart`. Buttons, menus, tooltips, shortcuts and the command palette all read it.
- **Icons:** `AppIcon` in `shared/app_icons.dart`, one value per meaning.
- **Tokens:** `Space`, `Radii`, `IconSizes` and `Motion` in `shared/theme/tokens.dart`. Multiples of a token are fine.
- **Colors:** read them with `context.theme`. `FixedColors` in `tokens.dart` holds the few that never change with the theme. The account palette (`kBrandColors`, `stableColor`) is in `models/account_colors.dart`, since `logic` needs it too.
- **Wording:** counts, relative times, countdowns and dates come from `utils/format.dart`.
- **Helpers:** `showAdaptive`, `confirm`, `showSnack` and `runAction` in `shared/overlays.dart`; `AppForm`, `SubmitButton` and `BusyButton` in `shared/forms.dart`; `BackPage` and `AppScaffold` in `shared/widgets/pages.dart`; `copyText` and `copyCode` in `shared/copy_text.dart`.

## Plugins

Plugins are imported only in `services`, `vault` and `main.dart`: `file_picker` (with `file_picker_web` for the web's save dialog), `local_auth`, `url_launcher`, `mobile_scanner`, `flutter_secure_storage` and `path_provider`. The one exception is the camera widget in `screens/scan/scanner_view.dart`.

**Why:** each platform difference and failure is handled once, in one wrapper, and the code above it runs in tests without a platform.

## Web and native pairs

Code that differs on the web comes as a pair of files that declare the same names, imported as:

```dart
import 'x_native.dart' if (dart.library.js_interop) 'x_web.dart';
```

| Pair | Native | Web |
| --- | --- | --- |
| `utils/kdf/background_kdf_native.dart`, `background_kdf_web.dart` | Key derivation in an isolate | Key derivation in `web/kdf-worker.js` |
| `services/time/network_time_io.dart`, `network_time_web.dart` | The network time Android 13 and later already has, otherwise the `Date` header of cloudflare.com, at start and then at most once an hour | The `Date` header of the app's own server, and no other request |
| `vault/storage/vault_repository_native.dart`, `vault_repository_web.dart` | Two files ([formats](formats.md#where-the-revision-is-kept)) | IndexedDB |
| `vault/storage/save_options.dart`, `save_options_web.dart` | The system save dialog | A save dialog, or a download where the browser has none |

`vault_revision.dart` exports the repository pair, so callers import one file.

## Tests

`test/` mirrors `lib/` path for path: `lib/x/y.dart` is tested in `test/x/y_test.dart`. `test/support/` holds the harnesses, the known answers and the fuzz mutations, and `test/fixtures/` the import samples and the format fixtures.

- Unit tests cover the code engine, formats, imports, restore, the archive and deletion rules, and each piece of logic taken out of a screen.
- Widget tests use `test/support/widget_harness.dart`, which runs storage and key derivation on the real clock and pumps screens at phone, tablet and desktop widths.
- Fuzz tests feed damaged copies of every import and stored format (`test/support/mutations.dart`). Each sits beside its format's tests as `*_fuzz_test.dart`, such as `test/logic/import/import_fuzz_test.dart`.
