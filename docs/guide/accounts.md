# Accounts

An account holds the setup key for one sign-in and makes its codes. This page covers using accounts. [Getting started](getting-started.md) covers adding them.

## Kinds

- **Time-based (TOTP):** a new code every period, usually 30 seconds.
- **Counter (HOTP):** a new code each time you select **Next code**.
- **Steam Guard:** five characters, a new code every 30 seconds.

## Copy a code

Select an account to copy its code. Screen readers announce the copy. The clipboard is cleared after 30 seconds and the code is kept out of clipboard history where the platform allows; [Security](security.md#clipboard) has the details.

## The list and the countdown

Pinned accounts come first, then the rest, each from A to Z by the name the row shows.

A segmented ring around each account counts down the code's period. The code turns red in its last 5 seconds. A counter-based account shows the ring unlit and a **Next code** button.

Time-based codes follow network time, so they stay right when the device clock is off. The app checks the time on its own; [Security](security.md#network-time) explains how.

## Details

Select the chevron, long-press or right-click an account to open its details. On windows 700 px and wider, selecting an account also opens them beside the list.

The details show:

- the code with **Copy code**, and the next code for a time-based account, or **Next code** for a counter-based one;
- **Pin**, **Export** and **Move or copy**;
- the setup key, hidden until you select **Show**, with **Copy**. Both ask the [access re-check](security.md#access-re-check);
- the type, algorithm, digits, and the period or counter;
- **Rename** and **Archive**.

**Rename** changes the service and account name without leaving the details.

**Pin** puts the account at the top of the list. **Unpin** puts it back in order.

## Search

**Search accounts** (Ctrl+F, or Cmd+F on Apple devices) matches word starts first, then any part of a name, then near misses, so "gihtub" still finds GitHub. Near misses count from 4 characters, with one typo allowed, or two from 8 characters.

Within each kind of match, pinned accounts come first.

Enter copies the top result's code when your text appears in its name, or when only one account is left. Why: a near miss alone could be the wrong account.

[Platforms](platforms.md#keyboard-shortcuts) lists the other search keys.

## Move or copy

**Move or copy** in the details sends the account to another vault that isn't archived. Choose the vault, then **Move** or **Copy**.

- Nothing is asked, since the passphrase opens every vault.
- Both vaults are saved together.
- If the other vault already holds the account, the app says so and changes nothing.

With no other vault in use, the app asks you to create one first.

## Export

Export shows QR codes another app can scan. Both ways below ask the [access re-check](security.md#access-re-check) first.

- **Export** in an account's details shows its setup QR code.
- **Export accounts**, in Settings under This vault, shows every account in the vault as Google Authenticator transfer QR codes, 10 accounts in each. A vault with one account gets its setup QR code.

Steam accounts, 7-digit accounts and accounts whose period isn't 30 seconds can't go in a transfer code. The app says how many were left out. Export them one at a time from their details.

Keep the codes private: they hold the setup keys.

## Archived accounts

Each vault has its own **Archived accounts**. It opens from Settings, under This vault, and from the command palette (Ctrl+K, or Cmd+K on Apple devices).

- **Archive**, in an account's details, moves the account there at once, with **Undo** right after. The account stays encrypted, and it is in backups.
- Select an archived account to see its details, with **Restore** and **Delete forever**.
- **Restore** puts the account back in the vault's list.
- **Delete forever** removes that account for good.
- **Delete all forever** removes every archived account in the vault for good.

Archive and Restore ask nothing. Why: neither loses anything, and Archive offers Undo. Delete forever and Delete all forever ask for confirmation, since they can't be undone.

Nothing is deleted automatically. An archived account stays until you delete it forever. Why: a setup key lost by mistake can lock you out of an account for good, while an archived account costs only a little space.

A merge from a backup never brings back an account this vault archived or deleted. [Backup and restore](backup-restore.md) explains how accounts merge.
