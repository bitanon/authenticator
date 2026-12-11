# Brand assets: notes for Bitanon Authenticator

Authenticator is the first Bitanon product, so its icon set the brand's style.

- `brand/brand.json` builds every output group. The fonts are the app's own Geist in `assets/fonts/`, with `OFL.txt`.
- The app draws the mark itself: `BrandMarkPainter` in `lib/shared/widgets/brand_mark.dart` (the b, on the seal and beside the app's name), `lib/shared/widgets/vault_seal.dart` (the seal on the first-run, unlock and About screens) and `SegmentRingPainter` in `lib/shared/widgets/countdown_ring.dart` (the code ring).
- The kit's colors are the theme's, in `lib/shared/theme/`. Change both together.
- Words follow AGENTS.md: say code and account, never OTP or token.
- After a change, run `dart run tool/check_consistency.dart`, which reads the SVG and Markdown files for dashes and hidden characters.

## Store screenshots

`tool/screenshots/store_screenshots_test.dart` captures the app into `brand/captures`, and `brand.json` frames them into `brand/play-store/screenshots`. Run it with `flutter test tool/screenshots/store_screenshots_test.dart`; it is not part of the test suite. Neither folder is tracked in git: the owner keeps the repository small, so the images are rebuilt on demand, here or by the manual Store screenshots workflow (`.github/workflows/screenshots.yml`), which uploads them as a download.

- It pumps `Shell` on each device in `screenshot_app.dart` (a Pixel 8, a foldable open and folded, 7-inch and 10-inch tablets, a Chromebook window and an Android XR panel), with the sample vaults in `sample_vaults.dart`: made-up people at services a reader knows.
- It loads every font in `FontManifest.json`, turns shadows back on (tests draw them flat), and draws Android's status bar and gesture handle, which a test has none of.
- Before each capture it sets code time early in a 30-second period, so no code shows red as about to change, and marks a time check so the Clock row reads "In step".
- The backup reminder is off for the account lists, so its banner stays out, and on in the settings shot.
- A new screen to show needs a scene in the test, then its capture name and caption in `brand.json`.
