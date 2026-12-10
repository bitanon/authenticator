# Bitanon brand kit

Bitanon Authenticator is the first Bitanon product, so its icon sets the brand's style. Everything here is drawn in code by [tools/build.py](tools/build.py) from the masters in [source/](source/).

## The identity

- **The b.** A 1 (the stem, with its flag) fused to a 0 (the ring): bits, and the first letter of Bitanon. It is the brand's mark; each product puts its own glyph in the 0.
- **The seal.** The app icon: a guilloche bezel with the unlock screen's index, the code ring, and the b stamped on an amber disc. Below 48 px the disc and b stand alone.
- **Guilloche.** Fine woven linework, as on banknotes and passports. It grows out of the engraved curves the app already draws.
- **Type.** Geist from `assets/fonts`. The logo lockups use SemiBold, with the product line in capitals tracked 18%. The banners set the name in Medium, the product line in SemiBold amber capitals tracked 22%, and the tagline in Regular at 60% ink.
- **Tagline.** Your codes, sealed under one passphrase.
- **Banners.** The engraving stays faint and clears behind the words, so the text always reads first.

| Color | Hex | Use |
| --- | --- | --- |
| Ground | `#0A0B0E` | Backgrounds |
| Surface | `#15171D` | The seal's face |
| Amber | `#F59E0B` | The mark, rings and engraving |
| Amber light | `#F8B648` | Top of the amber gradient |
| Ink | `#F4F4F2` | Text on dark |
| Ink on light | `#16181D` | Text on light |
| Amber on light | `#A15C07` | The product line on light |

## What is where

| Folder | Files |
| --- | --- |
| `source/` | The SVG masters. Change them through `tools/`, not by hand. |
| `logo/` | The icon, the small icon, the seal, the b in amber, black and white, and the lockup for dark and light grounds. |
| `play-store/` | `icon-512.png` (512 px, 32-bit PNG, square corners) and `feature-graphic-1024x500.png` (24-bit PNG, no alpha). |
| `app-store/` | `icon-1024.png` (1024 px, no alpha, square corners). |
| `banners/` | Open Graph `social` 1200 by 630, GitHub `github-social` 1280 by 640, `readme-banner` 1280 by 320, and `x-header` 1500 by 500. |
| `platforms/` | The app's icons for every platform, at the same paths as in the repo. |

`platforms/` holds the Android adaptive icon (foreground, background color and a monochrome layer for themed icons) with legacy icons for Android 7 and earlier, the iOS and macOS icon sets, the web favicon with regular and maskable icons, and the Windows `.ico` (16 to 256 px). To use them in the app, copy `platforms/` over the repo root.

Not included yet: store screenshots. They wait until the app's screens are final before release. Google Play needs at least two phone screenshots, and the App Store needs iPhone screenshots (and iPad ones if the app ships for iPad). They should be captures of the real app.

## Rebuild

```sh
python brand/tools/build.py
```

It needs Python 3.10 or later, Pillow, and Microsoft Edge or Google Chrome, which renders the SVGs (set `BRAND_BROWSER` to use another Chromium browser). It rewrites `source/` and every image.

- `tools/shapes.py` draws the b, the seal, the code ring and guilloche.
- `tools/masters.py` lays out each asset.
- `tools/glyphs.py` turns Geist text into paths, so the SVGs need no font.
- `tools/build.py` renders the masters at twice their size and exports every file.
