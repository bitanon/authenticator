# Restore and trash

This page explains how backups are restored and merged, how accounts move between vaults, and how both trashes work. [Features](features.md) lists everything else.

## Backup files

A backup is one `.anon` file that holds every vault, archived ones included. There is no backup of a single vault; the wizard below lets you choose which vaults and accounts to restore.

- **Holds:** every vault's name, color and dates, its accounts, its Trash and its deletion records.
- **Opens with:** the passphrase the app had when the backup was saved. There is no separate backup password.
- **File name:** `bitanon-backup-` and a random part.
- **Limit:** 64 MiB and 128 vaults.

The file is sealed with AES-256-GCM under the app's own key, the one its passphrase makes, so it opens with that passphrase. Each backup is reopened before it is saved, so a file that was saved can be opened.

## The restore wizard

1. **Choose a file.** A file that isn't a backup is refused before anything is asked.
2. **Open it.** A backup saved under the passphrase the app has now opens straight away. Otherwise the wizard asks for the passphrase the app had when the backup was saved. That check is against the file, so a wrong guess doesn't make the app wait.
3. **Choose what to do with each vault:**
   - **Add** keeps the vault's ID. It is offered when this device has no vault with that ID.
   - **Merge** brings its accounts into the vault on this device with the same ID.
   - **Add as copy** adds it under a new ID. A name that is taken gets " 2", " 3" and so on.
   - **Skip** leaves it out.
4. **Choose accounts.** Each vault's accounts appear with tick boxes. Accounts this device already holds are marked. Accounts the destination vault deleted are shown but can't be ticked: restore them from its Trash instead.
5. **Review the summary and select Restore.**

The restored vaults are sealed under the app's passphrase with the rest, whatever passphrase the backup opened with.

Everything is saved as one revision. If the vaults change while the wizard is open in a way that no longer fits your choices, nothing is saved and you start again. Cancelling any prompt saves nothing.

A vault on this device that is in **Archived vaults** can't be merged into. Restore it from Archived vaults first, or add the backup's vault as a copy.

A vault that was archived when the backup was saved comes back archived with Add and Add as copy. A merge keeps the vault on this device as it is.

Add and Add as copy with every account bring the vault's Trash too. With only some accounts chosen, the Trash stays behind.

**On first run** the wizard opens from the first-run page, and every vault in the backup starts as Add. The passphrase that opened the backup becomes the app's passphrase, and the app unlocks with the restored vaults. Two devices restored from the same backup share the same key, so backups saved on either open on the other without a prompt.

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

**Move or copy** in an account's details sends it to another vault in use. The passphrase opens every vault, so nothing is asked. Both vaults are saved in one revision. A move records a deletion in the source vault without putting the account in its Trash. If the destination already holds the account, the app says so and changes nothing.

## Trash

- **Delete** moves an account to its vault's **Trash**, with **Undo** right after. It stays there, still encrypted, and in backups, until you choose **Delete forever** or **Empty trash**. Both ask for confirmation.
- Tapping an account in Trash shows its details. **Restore** puts it back and clears its deletion record.

## Archived vaults

- Archived vaults opens only from Settings.
- **Archive vault** asks for confirmation only. The vault then moves to **Archived vaults**, with **Undo** right after.
- An archived vault stays encrypted with all its data, and is in backups. Its accounts can't be shown, changed or merged into until it is restored.
- **Restore** needs nothing. A name that is now taken gets " 2", " 3" and so on.
- **Delete forever** asks a final confirmation, then removes that vault for good. There is no way to empty Archived vaults in one step.

The code is in [restore.dart](../lib/features/backup/application/restore.dart), [restore_entry.dart](../lib/features/backup/application/restore_entry.dart) and [account_merge.dart](../lib/features/accounts/domain/account_merge.dart).
