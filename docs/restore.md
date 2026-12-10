# Restore and trash

This page explains how backups are restored and merged, how accounts move between vaults, and how both trashes work. [Features](features.md) lists everything else.

## Backup files

Both kinds of backup use the `.anon` extension.

| Kind | Holds | Opens with | File name | Limit |
| --- | --- | --- | --- | --- |
| One vault | That vault's own encrypted data, bound to its ID | The passphrase the vault had when it was saved | `bitanon-` and the start of the vault name in Base58 | 8 MiB |
| All vaults | Every vault that isn't deleted, each still sealed under its own passphrase | The backup password, then each vault's passphrase | `bitanon-all-` and the save time | 64 MiB and 128 vaults |

A full backup is sealed with AES-256-GCM under an Argon2id key from the backup password. Each backup is reopened before it is saved, so a file that was saved can be opened.

The file name of a one-vault backup holds part of the vault name, which anyone with the file can decode. Rename the file if that matters.

## The restore wizard

1. **Choose a file.**
2. **Unlock it.** A full backup asks for its password. A one-vault backup opens with the key of the vault in use when it is the same vault with the same passphrase, and asks for its passphrase otherwise.
3. **Choose what to do with each vault:**
   - **Add** keeps the vault's ID. It is offered when this device has no vault with that ID.
   - **Merge** brings its accounts into the vault on this device with the same ID.
   - **Add as copy** adds it under a new ID. A name that is taken gets " 2", " 3" and so on.
   - **Skip** leaves it out.
4. **Choose accounts.** Once a vault is opened with the passphrase it had when it was backed up, its accounts appear with tick boxes. Accounts this device already holds are marked. Accounts the destination vault deleted are shown but can't be ticked: restore them from its Trash instead.
5. **Review the summary and select Restore.** Any vault that still needs a passphrase asks for it then. A merge also needs the destination vault's passphrase, unless it's the open vault or still has the passphrase the backup's vault opened with.

When the vault on this device with the same ID has biometric unlock on, its passphrase prompts also offer **Use biometrics**. That opens the destination for a merge, and opens the backup's vault too when the backup was made under the passphrase the vault still has. A backup made under an earlier passphrase still needs that passphrase.

Everything is saved as one revision. If the vaults change while the wizard is open in a way that no longer fits your choices, nothing is saved and you start again. Cancelling any prompt saves nothing.

A vault on this device that is in **Archived vaults** can't be merged into. Restore it from Archived vaults first, or add the backup's vault as a copy.

A copy with only some accounts chosen is sealed again with just those accounts and an empty trash. A copy with every account keeps the backup's own encrypted data.

On a device with no vaults yet, such as on first run, every vault in the backup is added.

## How accounts merge

An account's ID is the SHA-256 hash of its setup QR content, so scanning the same QR code twice gives the same account. An account's credential is its kind, setup key, algorithm, digits and, for time-based kinds, its period. Renaming, pinning or advancing a counter keeps both the same.

- Accounts match by ID. The newer edit wins, and a tie keeps this device's copy.
- A counter-based account keeps the higher of the two counters, so no code is offered twice.
- The same ID with a different credential is refused.
- An incoming account whose credential this device already holds under another ID is left out and counted in the result. For a counter-based account, the one this device holds takes the higher counter.
- Incoming accounts that share a credential under different IDs are added once.
- Everything else is added.

## Deletion records

Each vault records the credential of every account it deleted, whether the account is in its Trash or was deleted forever.

- **A merge never brings back a deleted account.** A backup's own trash and deletion records are ignored too, so restoring never removes accounts from this device.
- **Add and Add as copy make a new vault** from the backup as it was. Another vault's deletion records don't reach it, so a copy can hold an account this device deleted since the backup. Untick the accounts you don't want.
- **Deliberate choices clear the record:** restoring the account from Trash, adding it again by hand or from a scan or file, and copying or moving it into the vault.

## Move or copy an account

**Move or copy** in an account's details sends it to another vault after you enter that vault's passphrase, or pass a biometric check when its biometric unlock is on. Both vaults are saved in one revision. A move records a deletion in the source vault without putting the account in its Trash. If the destination already holds the account, the app says so and changes nothing.

## Trash

- **Delete** moves an account to its vault's **Trash**, with **Undo** right after. It stays there, still encrypted, and in that vault's backups, until you choose **Delete forever** or **Empty trash**. Both ask for confirmation.
- Tapping an account in Trash shows its details. **Restore** puts it back and clears its deletion record.

## Archived vaults

- Archived vaults opens only from Settings.
- **Archive vault** asks for confirmation only. The vault then moves to **Archived vaults**, with **Undo** right after. If it was open, it locks first.
- An archived vault stays encrypted with all its data. It can't be opened, isn't in full backups and can't be merged into. Its ID stays reserved.
- Archiving keeps the vault's biometric unlock and its cached key, so a restored vault opens with biometrics again.
- **Restore** needs nothing. A name that is now taken gets " 2", " 3" and so on.
- **Delete forever** asks a final confirmation, then removes that vault and its cached biometric key for good. There is no way to empty Archived vaults in one step.

The code is in [restore.dart](../lib/features/backup/application/restore.dart), [restore_entry.dart](../lib/features/backup/application/restore_entry.dart) and [account_merge.dart](../lib/features/accounts/domain/account_merge.dart).
