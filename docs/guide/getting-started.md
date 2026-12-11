# Getting started

This page covers the first run, vaults, unlocking and adding accounts. [Accounts](accounts.md) covers using them once they are in.

## First run

Choose your passphrase. One passphrase opens all your vaults, and every backup made under it.

- **The rule:** at least 8 characters with a letter, a number and a symbol. A checklist under the field ticks each part as you type. Any letter counts, in any case or script. Why: the rule blocks the weakest choices without forcing a mix of cases.
- **The strength meter** appears once you start typing. It only advises. Several unrelated words make a strong passphrase.
- **You type it once.** **Show** lets you check it. Why: Show catches a typo, so there is no second field to type it again.
- **You always choose it.** The app never generates or suggests a passphrase. Why: a generated passphrase tends to be saved nowhere and lost.
- **It can't be recovered.** Bitanon never stores your passphrase. Write it down and keep it somewhere safe.
- **Set passphrase** is the only way to set it. Done or Enter in the field only closes the keyboard. Why: a half-typed passphrase is never used.

Where the device supports it, the form also has a **Biometric unlock** switch. [Security](security.md#biometric-unlock) explains biometric unlock.

The app then opens with one vault, Personal.

### Restore from backup

Below the form, **Restore from backup** brings back the vaults from a backup file instead. The passphrase that opens the backup becomes the app's passphrase. [Backup and restore](backup-restore.md) explains the wizard.

## Vaults

Vaults keep groups of accounts apart, such as work and family. One passphrase opens every vault: unlocking opens them all, locking closes them all, and moving between vaults never asks again.

The vault list shows each vault with its account count. On wide windows it is a rail beside the accounts.

- **New vault** asks only for a name, up to 40 characters. Two vaults in use can't share a name, whatever the case. An archived vault's name is free to use.
- **Rename** and **Archive vault** are in Settings, under This vault, and in a vault's menu (right-click or long-press its card).
- **Color**, in Settings under This vault, chooses one of six colors: Amber, Mint, Rose, Violet, Sky and Orange. It tints the vault's emblem and glow. A new vault starts with a color its ID picks.

Bitanon holds up to 128 vaults, archived ones included. Delete an archived vault forever to make room.

### Archived vaults

- **Archive vault** asks for confirmation, then moves the vault to **Archived vaults**, with **Undo** right after. Nothing in it is lost: it stays encrypted with all its accounts, and it is in backups.
- An archived vault's accounts can't be shown, changed or merged into until it is restored.
- **Archived vaults** opens only from Settings, under Backup. Select a vault there to see when it was created and how many accounts it holds.
- **Restore** puts it back in the vault list. A name that is now taken gets " 2", " 3" and so on.
- **Delete forever** asks a final confirmation, then removes the vault and its accounts for good.
- There is no button to delete every archived vault at once. Why: a vault holds many accounts, so vaults are deleted forever one at a time, on a page out of the daily path.

Archive vault and Delete forever ask only for confirmation, never for the passphrase. [Security](security.md#access-re-check) explains why.

## Unlocking

Enter your passphrase and select **Unlock**. It opens every vault.

Where biometric unlock is on, **Use biometrics** opens them too.

Each wrong passphrase makes the app wait before the next try, and the wait grows with each one. The app also locks itself after a while without input. [Security](security.md) explains the wait, auto-lock and biometric unlock.

## Adding accounts

**Add account**, in a vault, offers the ways below. Scanning, pasting a link and importing open a review list before anything is saved.

### Scan a QR code

- **From the camera** on Android, iOS, macOS and the web.
- **From an image** on Android, iOS and macOS, such as a screenshot of a website's setup page: **Choose a QR code image** in **Add account**, or **Choose an image** on the scan page. No camera is needed.

It reads the setup QR code a website shows, and Google Authenticator export codes. To move accounts from Google Authenticator, open its menu, choose Transfer accounts, then Export, and scan each code it shows. When a code is one part of several, scan the other parts after adding the first.

Windows and Linux can't read QR codes. Paste the setup link, enter the setup key or import a file there.

### Paste a setup link

**Paste a setup link** takes the link behind a QR code: an `otpauth://` link from a website or another authenticator, or an `otpauth-migration://` link from a Google Authenticator export. Put each link on its own line; other lines are ignored. For an export in several parts, paste the parts you have, and add the others after.

### Enter a setup key

Type the key a website shows instead of a QR code.

- **Type:** Time-based, Counter or Steam.
- **Service** and **Account:** the names the list shows.
- **Setup key:** the key itself.
- **Counter:** for a counter-based account, the counter to start from, 0 by default.
- **More options:** the algorithm (SHA-1, SHA-256 or SHA-512), the digits (6, 7 or 8) and, for a time-based account, the period (1 second to 1 day, 30 by default). A Steam account has no more options.

Pasting an `otpauth://` setup link into the Setup key field fills in the form. **Add account** saves the account at once.

### Import from a file

**Import from a file** reads an export from another app:

- Aegis, plain or encrypted.
- 2FAS, plain or encrypted.
- Bitwarden JSON, plain. Only the authenticator keys are read: passwords and every other field are ignored.
- andOTP, plain.
- Ente Auth, plain, or any list of `otpauth://` links.

An encrypted file asks for the password you chose when you exported it.

Files over 8 MiB are refused. A file with more than 1,000 accounts is refused too: split it and import each part. [Security](security.md#imports-and-logs) explains these limits.

### Review before saving

Every scan, pasted link and import opens **Review accounts**. Tick the accounts to add, and rename any of them first.

- Accounts already in this vault are marked and can't be ticked.
- An account that appears twice in the list is marked the second time and can't be ticked.
- Accounts this vault archived or deleted start unticked. Tick one to add it again.
- Accounts that couldn't be read are counted and left out.

### Delete the export file

After a plain (unencrypted) import, the app reminds you to delete the file, since it holds your setup keys without protection. Delete it, and empty any trash or downloads folder it passed through.

### An empty vault

A vault with no accounts shows **Add your first account**, with the ways to add one.
