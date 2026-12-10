# Security policy

Bitanon Authenticator guards the keys to people's accounts, so security reports come first.

## Report a vulnerability

Report it privately through [GitHub's private vulnerability reporting](https://github.com/bitanon/authenticator/security/advisories/new). Please don't open a public issue, pull request or discussion for it.

Include what you can:

- what an attacker could do, and what they would need first (a stolen device, a backup file, a malicious import file, code running on the device);
- the platform and app version;
- steps or a file that shows it. Never send real setup keys, codes or passphrases. One passphrase opens every vault, so use a separate install, such as a spare device or another browser profile, with a test passphrase and test accounts.

You'll get a reply within a week. Once a fix ships, the advisory is published with credit to you, unless you'd rather stay unnamed.

## Supported versions

Only the latest release gets security fixes.

## In scope

- Vault encryption, key derivation and the stored formats
- Backup files and the restore wizard
- Import parsers, QR codes and `otpauth` links
- Biometric unlock, auto-lock, the wrong-passphrase wait and screen-capture protection
- Anything that puts a passphrase, setup key, code or vault content in a log, an error message, the clipboard history or another app

Weaknesses of the device itself (an unlocked, rooted or compromised device) and attacks that need the app's passphrase are out of scope.
