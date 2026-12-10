---
name: release-checklist
description: Cut a Bitanon Authenticator release. Use when asked to release, tag, ship or publish a version, or to bump the app version.
---

# Release checklist

Work through these in order. Ask the user before each step that publishes something: pushing, tagging, publishing the draft.

## Before the first release only

- The repository is public, so About's Source code and Report a problem links work and build provenance attestations are free.
- The privacy page from `docs/privacy.md` is live at https://bitanon.dev/authenticator/privacy.
- Private vulnerability reporting is on in the repository settings, as `SECURITY.md` promises.
- From now on, any change to a stored format bumps its version and adds a migration with tests (AGENTS.md).

## Prepare

1. Pick the version with the user, then run `dart run tool/bump_version.dart patch|minor|major|1.2.3`. It changes `pubspec.yaml` and `appVersion` together and raises the build number.
2. Check that `docs/features.md`, `docs/restore.md` and `docs/decisions.md` describe what ships.
3. Run `dart run tool/verify.dart` and fix anything it reports.
4. Commit as "Release 1.2.3", with no attribution lines.

## Build

1. Tag `v1.2.3` on that commit and push the commit and the tag.
2. Watch the Build packages run with `gh run watch`. The release job stops when the tag doesn't match `pubspec.yaml`.
3. Signing runs only for the platforms whose secrets are set (SETUP.md, CI signing). Say which packages are unsigned.

## Check the draft

1. Download the draft's files and check them: `sha256sum -c SHA256SUMS`, then `gh attestation verify <file> -R bitanon/authenticator` for each.
2. Run the release smoke checks in SETUP.md on each platform, or list which ones the user still has to do on devices.
3. Once the user confirms, publish the draft: `gh release edit v1.2.3 --draft=false`.
