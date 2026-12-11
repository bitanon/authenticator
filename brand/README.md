# Bitanon brand kit

Bitanon Authenticator is the first Bitanon product, so its icon set the brand's style. Every image here is drawn in code by the shared [brand-assets skill](https://github.com/bitanon/agent-skills/tree/main/plugins/brand/skills/brand-assets), which holds the identity, the colors, the type and the scripts. [brand.json](brand.json) sets this product's name, tagline and outputs, and [source/](source/) holds the SVG masters built from it.

## The identity

- **The b.** A 1 (the stem, with its flag) fused to a 0 (the ring): bits, and the first letter of Bitanon. It is the brand's mark; each product puts its own glyph in the 0.
- **The seal.** The app icon: a guilloche bezel with the unlock screen's index, the code ring, and the b stamped on an amber disc. Below 48 px the disc and b stand alone.
- **Guilloche.** Fine woven linework, as on banknotes and passports. It grows out of the engraved curves the app already draws.
- **Tagline.** Your codes, sealed under one passphrase.
- **Banners.** The engraving stays faint and clears behind the words, so the text always reads first.

The colors and the type are in the skill.

## What is where

| Path | Holds |
| --- | --- |
| `brand.json` | The product's name and tagline, the fonts and the output groups. |
| `source/` | The SVG masters. Change them through the skill's scripts or `brand.json`, not by hand. |
| `logo/` | The icon, the small icon, the seal, the b in amber, black and white, and the lockup for dark and light grounds. |
| `play-store/` | `icon-512.png` (512 px, 32-bit PNG, square corners), `feature-graphic-1024x500.png` (24-bit PNG, no alpha) and `description.txt`. |
| `play-store/screenshots/` | Not tracked in git. The Google Play screenshots, numbered in upload order: `phone/` (8, 9:16), `foldable/` (unfolded 1:1 and 4:3, folded 10:16), `tablet-7/`, `tablet-10/`, `chromebook/` and `android-xr/` (4 each, 16:9). |
| `captures/` | Not tracked in git. The app's screens the screenshots frame, made by `tool/screenshots/store_screenshots_test.dart`. |
| `app-store/` | `icon-1024.png` (1024 px, no alpha, square corners). |
| `banners/` | Open Graph `social` 1200 by 630, GitHub `github-social` 1280 by 640, `readme-banner` 1280 by 320, and `x-header` 1500 by 500. |
| `platforms/` | The app's icons for every platform, at the same paths as in the repo. |

`platforms/` holds the Android adaptive icon (foreground, background color and a monochrome layer for themed icons) with legacy icons for Android 7 and earlier, the iOS and macOS icon sets, the web favicon with regular and maskable icons, and the Windows `.ico` (16 to 256 px). To use them in the app, copy `platforms/` over the repo root.

The App Store screenshots are not made yet: iPhone shots at 1290 by 2796, and iPad ones if the app ships for iPad.

## Rebuild

With [agent-skills](https://github.com/bitanon/agent-skills) checked out beside this repository, from the repository root:

```sh
python ../agent-skills/plugins/brand/skills/brand-assets/scripts/build.py brand
```

It needs Python 3.10 or later, Pillow, and Microsoft Edge or Google Chrome, which renders the SVGs (set `BRAND_BROWSER` to use another Chromium browser). It rewrites `source/` and every image.

The screenshots are not tracked in git, since they are large and rebuilt from code: the capture test, the captions in `brand.json` and the kit. To get them, run the **Store screenshots** workflow from the Actions tab and download `play-store-screenshots` from the run (kept 90 days). To build them here instead, which takes a few minutes:

```sh
flutter test tool/screenshots/store_screenshots_test.dart
python ../agent-skills/plugins/brand/skills/brand-assets/scripts/build.py brand --only screenshots
```
