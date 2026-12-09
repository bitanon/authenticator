# Vault restore and merge

Vaults are saved as versioned, authenticated `.anon` files. Each encrypted payload is bound to its vault ID. Display names can change without changing that ID.

## Restore from a backup

- **Inside a vault**, choose **Restore from .anon** to add accounts to that open vault. Supply the passphrase used when the source file was saved. The destination needs no separate merge confirmation.
- **From Your vaults**, choose an existing `.anon` destination or create a new vault. Locked destinations require their own passphrase.
- **From a ZIP**, enter the generated ZIP password, review the catalog, and choose whether to merge matching vaults, keep separate copies, or skip them. Each selected `.anon` must open with its vault passphrase before anything is saved. Bitanon reuses an authorized destination key when it can open the source. A separate copy receives a fresh vault ID and a unique name.
- **Verify backup** runs the same file and credential checks without saving changes. Dismissing any restore prompt cancels the operation and saves nothing. If a competing write changes the vaults during a restore, nothing is saved. Start the restore again.

ZIPs accept up to 128 vaults and 64 MiB. Individual `.anon` files accept up to 8 MiB. The ZIP catalog is encrypted. ZIP entry names are numbered, and the ZIP filename contains its creation timestamp. A standalone file's Base58 name prefix exposes part of the vault name. Local vault names are visible in the locked vault list.

## Merge accounts and recover deleted entries

Entry IDs use the SHA-256 hash of the original QR content, or of the generated setup URI for manual and Google Authenticator accounts. Renaming an entry keeps its ID and updates its edit timestamp.

- When IDs and TOTP credentials agree, keep the latest edit. Keep the destination on a timestamp tie.
- Treat different TOTP credentials under the same ID as invalid. If two IDs unambiguously describe the same TOTP credential, keep the destination and report the duplicate.
- The destination's deletion records suppress entries it previously removed. Use **Recover deleted accounts** from inside that vault with a `.anon` that includes the entries. Adding or importing an account again by hand also clears its deletion record. Deletions in another vault's backup do not delete local entries.
- A local vault merge needs both vaults unlocked or their passphrases. It saves the destination and removes the source in the same revision. ZIP restores commit all selected changes as one revision.

See [the restore implementation](../lib/features/backup/application/backup.dart).
