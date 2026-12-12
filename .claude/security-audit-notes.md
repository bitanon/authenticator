# Security audit: notes for the authenticator

Read with the shared `security-audit` skill
(<https://github.com/bitanon/agent-skills/blob/main/plugins/dart/skills/security-audit/SKILL.md>,
or `../agent-skills/plugins/dart/skills/security-audit/SKILL.md`). These notes
add only what it cannot know, and win where the two disagree.

## Attacker model

- A1, remote: the network, and any file shared to the app (imports,
  backups, QR images).
- A2, a thief or a copy: a locked device, a backup file, an OS backup.
- A3, brief hands-on access to an unlocked app.
- A4, another app or user on the same device.
- Root, and a compromised OS, are out of scope.
  [Vault security](../docs/develop/vault-security.md) ("What it does not
  protect against") lists the rest.

## Surfaces

- The vault envelope and key derivation: `vault/crypto/`, `utils/kdf/`
  and the web worker built from `tool/kdf_worker.dart`.
- Unlocking, the wrong-passphrase wait, biometric unlock, auto-lock and the
  access re-check before sensitive actions: `vault/session/`.
- Backups, export, restore and every import format: `vault/actions/`,
  `logic/import/`.
- What the screens show and copy: setup keys, codes, the clipboard.
- Platform storage: Keychain and Keystore options, Android backup
  exclusion.
- The web build and its hosting, including the CSP.
- The release and signing pipeline.

## Accepted risks

- Passphrase strength is advisory: the meter warns and refuses nothing.
- Biometric unlock accepts any biometric enrolled on the device; the
  platform decides, not the app.

## Traps

- The Security rules in AGENTS.md are the baseline: a breach of one is a
  finding.
- convertlib, hashlib and cipherlib are audited in their own repositories.
  Here, review only the calls the app makes, at the versions in
  `pubspec.lock`.
