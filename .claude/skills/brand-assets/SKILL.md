---
name: brand-assets
description: Update or generate Bitanon brand images, such as the app icon, platform icons, store graphics, banners, logos and lockups. Use when asked to change the icon, logo, brand colors or tagline, to add a banner or store image, or to regenerate the brand kit.
---

# Brand assets

Every brand image is drawn in code in `brand/tools`, and `brand/README.md` lists each file and its spec. Never edit the PNGs or `brand/source/*.svg` by hand: change the code and rebuild.

## Keep the identity

- **The b**: a 1 (stem with a flag) fused to a 0 (ring). It is `bit_b` in `shapes.py`, and `BrandMarkPainter` in `lib/shared/widgets/brand_mark.dart` draws the same shape in the app, on the seal and beside the app's name. Change both together.
- **The seal** is the app icon: a guilloche rim with a gap for the amber index, the code ring (24 segments, each filling 62% of its step, as in `SegmentRingPainter`), the face, and the b on the amber disc. At 32 px and below the amber disc and b stand alone (`icon-small`).
- **Guilloche** engraving is the brand's style. New pieces carry the b, the seal or guilloche; plain locks and rings were rejected as generic.
- **Colors** come from `lib/shared/theme`: ground `#0A0B0E`, surface `#15171D`, amber `#F59E0B` to `#F8B648`. **Type** is Geist, turned into paths by `glyphs.py`, so the SVGs need no font: SemiBold in the lockups, and in the banners the weights, sizes and colors in `BANNER_TYPE` in `masters.py`.
- **Banners** keep the engraving faint (opacity 0.11, fading out toward the edges) and clear it behind the words. The user found brighter rings made the text hard to read.
- **Words** follow AGENTS.md: say code and account, never OTP or token. The name, product line and tagline are `NAME`, `PRODUCT` and `TAGLINE` in `masters.py`.

## Change or add an asset

- Shapes are in `shapes.py`, each asset's layout in `masters.py`, and sizes and output paths in `export` in `build.py`.
- For a new asset, add a function to `masters.py` that returns `(svg, width, height)`, add it to `all_masters`, save it in `export`, and list it in `brand/README.md`.

## Build

```sh
python brand/tools/build.py
```

It needs Python 3.10 or later, Pillow, and Edge or Chrome (`BRAND_BROWSER` picks another). It rewrites `brand/source` and every image in about 35 seconds.

## Check

1. Look at the results before showing them. Put the PNGs on one HTML contact sheet in the scratchpad, screenshot it with headless Edge and read it. Check the icon at 1024, 180, 60, 32 and 16 px; the Android foreground inside its 66 dp safe circle; the themed (monochrome) icon; the maskable icon inside its 80% circle; and banner text against the engraving.
2. Headless Edge returns before it writes the screenshot, so wait for the file. It can also capture before it finishes drawing, which leaves a black block in the image: rebuild if one appears. Use a fresh `--user-data-dir` for each run, and `--default-background-color=00000000` for transparency.
3. Store rules: App Store and iOS icons have no alpha channel, the Play feature graphic is 1024 by 500 with no alpha, and the Play icon is 512 px.
4. Run `dart run tool/check_consistency.dart`. It reads SVG, Python and Markdown for dashes and hidden characters.
5. Show the user the rendered result and get a go-ahead before installing it in the app.

## Install in the app

From the repo root, `cp -r brand/platforms/. .` replaces the Android, iOS, macOS, web and Windows icons. If the b or the seal changed, update `brand_mark.dart` and `vault_seal.dart` to match, and the brand entry in `docs/decisions.md`.

## Store screenshots

Not made yet: they wait until the user asks, when the screens are final before release. Capture the real app rather than mockups:

- Write a Flutter test that pumps `Shell` with the `test/support/harness.dart` harness, sample vaults and accounts imported with `accountActions.import`.
- Load every font in `FontManifest.json` with `FontLoader`, or tests draw boxes for text and icons.
- Turn the backup reminder off so its banner stays out of the shots.
- Wrap the app in a `RepaintBoundary` and save `toImage(pixelRatio: 3)` from inside `tester.runAsync`.

Then frame the captures with captions in `masters.py`. The App Store takes iPhone shots at 1290 by 2796 and iPad shots at 2752 by 2064. Google Play takes 9:16 or 16:9 with sides from 320 to 3840 px.
