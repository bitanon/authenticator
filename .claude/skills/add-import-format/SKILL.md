---
name: add-import-format
description: Add a new account import format to Bitanon Authenticator, such as another authenticator app's export file. Use when asked to import from an app or file type the app doesn't read yet.
---

# Add an import format

Get a real export from the app, or its documented format, before writing code. Never put real secrets in the repository; make a test account in that app.

## Reader

1. Add `lib/features/accounts/domain/import/<format>.dart` with one function that turns the decoded file into `List<Account?>`. Read only the authenticator fields: issuer, name, secret, algorithm, digits, period or counter. Ignore everything else, passwords and notes included, and never keep it.
2. Build accounts with `createAccount` from `otpauth.dart`, which cleans names with `cleanAccountName`. Return null for an entry the app can't use; `_found` counts it as skipped.
3. Detect the format in `parseAccountFile` in `account_file.dart`, by a field only that format has. Keep the checks for the other formats first when theirs are stricter.
4. Stop at `maxImportAccounts`: throw `AppError.tooManyAccounts` rather than reading on.

## Encrypted variant

1. Without a password, throw `AppError.needsPassword`; the UI then asks for one. A wrong password throws `AppError.wrongCredential`.
2. Derive the key with `deriveKeyInBackground`, never on the UI thread. Add a `KdfKind` in `lib/shared/key_derivation.dart` when the function is new; the web worker reads the same request, so rebuild it with `dart compile js -O2 tool/kdf_worker.dart -o web/kdf-worker.js`.
3. Bound every cost the file controls, as Aegis's `_affordable` does for scrypt, so a crafted file can't stall or exhaust the device. Bound the number of key slots too.
4. Open with AES-GCM from cipherlib and map its failures to `wrongCredential`.

## Tests and docs

1. Add a sample to `test/fixtures/import/` and a test next to the others in `test/features/accounts/domain/import/`. Check it against values computed outside Dart, such as the app's own export or a Python script, not only a round trip.
2. For the encrypted variant, test the right password, a wrong one and a missing one, and a file whose costs are out of bounds.
3. Add the format to the fuzz test so truncated and corrupted copies of the sample only ever throw `AppError`.
4. Name the format in the Import from a file option (`add_account_sheet.dart`) and in `docs/features.md`.
5. Run `dart run tool/verify.dart`.
