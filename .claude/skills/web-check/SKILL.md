---
name: web-check
description: Build the Bitanon Authenticator web app and check it in a browser. Use after changes to web/, the content security policy, fonts, the key worker or anything the web build loads, and before a release.
---

# Web check

## Build

```sh
node tool/prepare_web.mjs
dart compile js -O2 tool/kdf_worker.dart -o web/kdf-worker.js
flutter build web --release --no-web-resources-cdn
```

`prepare_web.mjs` checks every file it downloads against a pinned hash. If it stops after a Flutter upgrade, run it with `--update-fonts` and show the user the change to `tool/web_fonts.lock`.

## Serve

Serve `build/web` over HTTP on localhost, for example `npx http-server build/web -p 8080 -c-1`, and open it in Chrome. Use a fresh profile, since the app keeps vaults in the site's storage.

## Check

1. The console shows no content security policy violation and no request to another origin, from start to unlock.
2. Create a vault. Unlocking it runs Argon2id in `kdf-worker.js`; the page stays responsive meanwhile.
3. Import the encrypted Aegis and 2FAS samples from `test/fixtures/import/`; their key derivation runs in the worker too.
4. The scanner opens (`zxing.js` loads from the same origin) and reading a QR code from an image works.
5. With the network blocked in the developer tools, account names in Chinese, Japanese and emoji still render.
6. Resize to 400, 900 and 1400 px: one page, two panes, then the rail with two panes.
7. Reload: the vault stays, and settings such as the theme stay.

Report each check as passed or failed, with the console text for a failure. Never paste a vault's contents or a passphrase into the report.
