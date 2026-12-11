# Backup and restore

The app sends your vaults nowhere: you move them with backups you save. This page explains backup files, the reminder, the restore wizard and how restored accounts merge. [Security](security.md) covers the passphrase and how files are sealed.

## Backup files

**Back up all vaults** saves every vault in one encrypted `.anon` file. It is in Settings (Backup), on the reminder and in the command palette. You choose where the file goes; some browsers save it straight to the downloads folder.

- **Holds:** every vault, archived ones included, with its name, color and dates, its accounts, its **Archived accounts** and its deletion records. Settings are not included.
- **Opens with:** the passphrase the app had when the backup was saved. There is no separate backup password.
- **File name:** `bitanon-backup-`, then a code made from the time it was saved.
- **Limit:** 64 MiB and 128 vaults.
- **Checked before saving.** The app opens every backup again before it is saved, so a file that was saved can be opened. The message says "Backup checked and saved". Why "checked": the app can't read the saved file back on every platform.

```mermaid
flowchart LR
  B["Back up all vaults"] --> S["Seal every vault,<br/>archived ones included,<br/>under the app's key"]
  S --> C["Open the result again<br/>to check it"]
  C --> D{"Save dialog"}
  D -->|Saved| M["Record when,<br/>for the reminder"]
  M --> OK["Backup checked and saved"]
  D -->|Cancelled| N["Nothing recorded"]
```

The file is sealed with AES-256-GCM under the app's own key, the one its passphrase makes, and marked as a backup, so it can't stand in for the app's own data.

Why one file of every vault: one kind of file to keep safe, and the restore wizard already lets you choose which vaults and accounts to bring back. Archived vaults are included, so archiving a vault never takes it out of your backups. There is no backup of a single vault.

## The backup reminder

```mermaid
stateDiagram-v2
  state "No banner" as quiet
  state "Changes since the last backup" as shown
  [*] --> quiet
  quiet --> shown: Accounts change, a restore after setup, or Change passphrase
  shown --> quiet: Back up
  shown --> quiet: Dismiss, until the next change
```

- A banner above the accounts says "Changes since the last backup" when something changed since the last backup. Its **Back up** button backs up all vaults.
- Any change to accounts, a restore once the app is set up, and **Change passphrase** count as changes. A restore on first run doesn't, since the backup it came from already holds everything it brought. Changes to vaults themselves (a new vault, a rename, a color, archiving, restoring or deleting a vault forever) don't, since they change no account.
- Dismissing the banner holds until the next change.
- **Backup reminder** in Settings (Backup) turns the banner off.

The time of the last backup is stored unencrypted, beside the vaults: see [what is stored unencrypted](security.md#what-is-stored-unencrypted).

## The restore wizard

**Restore from backup** opens the wizard from first run, Settings (Backup) and the command palette. It isn't on the vault list, since a restore is rare. Nothing changes until you select **Restore**.

```mermaid
flowchart TB
  F["Choose a file"] --> B{"Is it a backup?"}
  B -->|No| R["Refused, nothing asked"]
  B -->|Yes| K{"Saved under the app's<br/>current key?"}
  K -->|Yes| O["Opens"]
  K -->|"No, or on first run"| P["Enter the passphrase<br/>it was saved under"]
  P -->|"Wrong: try again, no wait"| P
  P -->|Right| O
  O --> V["Choose what to do<br/>with each vault"]
  V --> A["Choose accounts"]
  A --> S["Restore"]
  S --> C{"Vaults changed meanwhile,<br/>so the choices no longer fit?"}
  C -->|Yes| X["Nothing saved:<br/>start again"]
  C -->|No| D["Saved as one revision"]
```

1. **Choose a file.** A file that isn't a backup is refused before anything is asked. A backup saved by a newer version of Bitanon is refused with a message to update the app first.
2. **Open it.** A backup saved under the app's current key opens straight away. That is one saved here since first run or the last **Change passphrase**, or one saved on a device that shares this key (see [On first run](#on-first-run)). Otherwise the wizard asks for the passphrase the app had when the backup was saved, even when it is the same as now, since setting a passphrase on first run and each **Change passphrase** make a new key. That check is against the file, so a wrong guess doesn't make the app wait.
3. **Choose what to do with each vault.** Each vault says whether it is on this device, in **Archived vaults** here, or archived in the backup. [Choices for each vault](#choices-for-each-vault) lists what each one offers.
4. **Choose accounts.** Each vault's accounts appear with tick boxes. With Merge, accounts the vault on this device already holds are marked "Already here", and accounts it archived, deleted or moved away are shown but can't be ticked. An archived one says to restore it from **Archived accounts**; the others can be added again by hand, or with **Add as copy**. Changing what to do with a vault keeps the accounts you unticked.
5. **Review the summary and select Restore.** The message says how many vaults were restored and, after a merge, how many chosen accounts were left out because the vault already had their credential under another ID.

The restored vaults are sealed under the app's passphrase with the rest, whatever passphrase the backup opened with.

Everything is saved as one revision. If the vaults change while the wizard is open in a way that no longer fits your choices, such as in another window, nothing is saved and you start again. Cancelling any prompt saves nothing. Auto-lock keeps running while a backup is open in the wizard, and locking closes the wizard without saving.

The app holds up to 128 vaults, archived ones included. A restore that would pass that is refused.

### Choices for each vault

What a vault from the backup offers depends on whether this device has a vault with the same ID:

```mermaid
flowchart LR
  V["A vault in the backup"] --> Q{"Does this device have<br/>a vault with its ID?"}
  Q -->|No| A["Add or Skip"]
  Q -->|"Yes, in use"| M["Merge, Add as copy<br/>or Skip"]
  Q -->|"Yes, in Archived vaults"| C["Add as copy or Skip"]
```

- **Add** keeps the vault's ID.
- **Merge** brings the chosen accounts into the vault on this device with the same ID. [How accounts merge](#how-accounts-merge) says which ones it takes.
- **Add as copy** adds it under a new ID.
- **Skip** leaves it out.

The first choice offered is selected to start. With Add and Add as copy, a name already in use gets " 2", " 3" and so on.

### On first run

- The wizard opens from **Restore from backup** on the first-run page, and always asks for the backup's passphrase.
- Every vault in the backup starts as Add.
- The passphrase that opened the backup becomes the app's passphrase, and the app unlocks with the restored vaults. Biometric unlock starts off; turn it on in Settings.

```mermaid
sequenceDiagram
  actor You
  participant W as Restore wizard
  participant A as Bitanon
  You->>W: Restore from backup, then choose a file
  W->>You: Enter the passphrase it was saved under
  You->>W: The passphrase
  W->>W: Every vault starts as Add
  You->>W: Restore
  W->>A: The chosen vaults, sealed under that passphrase
  A->>You: Unlocked, with biometric unlock off
```

Why: you keep one passphrase to remember. The device that saved the backup and every device restored from it also share one key until one of them changes its passphrase, so backups saved on any of them open on the others without a prompt.

## How accounts merge

An account's ID is the SHA-256 hash of its setup QR content, so scanning the same QR code twice gives the same account. An account's credential is its kind, setup key, algorithm, digits and, for time-based kinds, its period. Renaming, pinning or advancing a counter keeps both the same.

```mermaid
flowchart TB
  I["An account from the backup"] --> D{"Archived or deleted<br/>in this vault?"}
  D -->|Yes| L0["Shown, but can't be ticked"]
  D -->|No| S{"Same ID<br/>in this vault?"}
  S -->|Yes| SC{"Same credential?"}
  SC -->|Yes| N["Kept once: the newer edit wins,<br/>a tie keeps this device's copy"]
  SC -->|No| X["The restore stops,<br/>nothing is saved"]
  S -->|No| H{"Same credential<br/>under another ID?"}
  H -->|Yes| L["Left out, counted<br/>as already here"]
  H -->|No| A["Added"]
```

- Accounts match by ID. The newer edit wins, and a tie keeps this device's copy.
- A counter-based account keeps the higher of the two counters, so no code is offered twice.
- The same ID with a different credential is refused, and the restore saves nothing.
- An incoming account whose credential the vault already holds under another ID is left out and counted in the result. For a counter-based account, the one the vault holds takes the higher counter. Other vaults on this device aren't checked.
- Incoming accounts that share a credential under different IDs are added once, and the rest are left out and counted the same way.
- Everything else is added.

## Deletion records

Each vault records the credential of every account it archived, whether the account is still in its **Archived accounts** or was deleted forever. Moving an account to another vault records one in the vault it left, without archiving it there. **Delete forever** and **Delete all forever** keep the record.

```mermaid
flowchart LR
  A["Archive an account,<br/>or move it to another vault"] --> R["The vault records<br/>its credential"]
  R -->|"Delete forever"| R
  R -->|"Restore it, add it again,<br/>or copy or move it back in"| C["Record cleared"]
  R -.->|"A merge"| L["Leaves the account out"]
```

- **A merge never brings back an archived or deleted account.** A backup's own Archived accounts and deletion records are ignored too, so restoring never removes accounts from this device.
- **Add and Add as copy make a new vault** from the backup as it was. Another vault's deletion records don't reach it, so a copy can hold an account this device archived since the backup. Untick the accounts you don't want.
- **Deliberate choices clear the record:** restoring the account from Archived accounts, adding it again by hand or from a scan or file, and copying or moving it into the vault.

## Archived vaults and accounts in a restore

- A vault on this device that is in **Archived vaults** can't be merged into. Restore it from Archived vaults first, or add the backup's vault as a copy.
- A vault that was archived when the backup was saved comes back archived with Add and Add as copy. A merge keeps the vault on this device as it is.
- Add and Add as copy with every account bring the vault's **Archived accounts** too. With only some accounts chosen, they stay behind.

[Archived accounts](accounts.md#archived-accounts) and [Archived vaults](getting-started.md#archived-vaults) explain the rest.
