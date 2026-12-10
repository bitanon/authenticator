# Brand assets: notes for Bitanon Authenticator

Authenticator is the first Bitanon product, so its icon set the brand's style.

- `brand/brand.json` builds every output group. The fonts are the app's own Geist in `assets/fonts/`, with `OFL.txt`.
- The app draws the mark itself: `BrandMarkPainter` in `lib/shared/widgets/brand_mark.dart` (the b, on the seal and beside the app's name), `lib/shared/widgets/vault_seal.dart` (the seal on the first-run, unlock and About screens) and `SegmentRingPainter` in `lib/shared/widgets/countdown_ring.dart` (the code ring).
- The kit's colors are the theme's, in `lib/shared/theme/`. Change both together.
- Words follow AGENTS.md: say code and account, never OTP or token.
- After a change, run `dart run tool/check_consistency.dart`, which reads the SVG and Markdown files for dashes and hidden characters.

## Store screenshots

Not made yet: they wait until the owner asks, when the screens are final before release. Capture the real app rather than mockups:

- Write a Flutter test that pumps `Shell` with `loadHarness` and `pumpScreen` from `test/support/widget_harness.dart`, with sample vaults and accounts imported through `accountActions.import` inside `runReal`.
- Load every font in `FontManifest.json` with `FontLoader`, or the test draws boxes for text and icons.
- Turn the backup reminder off, so its banner stays out of the shots.
- Wrap the app in a `RepaintBoundary` and save `toImage(pixelRatio: 3)` from inside `tester.runAsync`.

Then frame the captures with captions, as a new master in the kit. The App Store takes iPhone shots at 1290 by 2796 and iPad shots at 2752 by 2064. Google Play takes 9:16 or 16:9 with sides from 320 to 3840 px, and at least two phone shots.
