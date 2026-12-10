import 'package:material_ui/material_ui.dart';

/// Spacing steps. Every gap and padding uses one of these.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Corner radii: fields and square buttons, buttons, cards, sheets and
/// pills.
abstract final class Radii {
  static const double sm = 14;
  static const double md = 18;
  static const double lg = 22;
  static const double sheet = 28;
  static const double pill = 999;
}

/// Icon sizes: inline, standard, large and the unlock seal's hub.
abstract final class IconSizes {
  static const double sm = 18;
  static const double md = 22;
  static const double lg = 28;
  static const double xl = 38;
}

/// Animation and message timing.
abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 600);
  static const curve = Cubic(0.32, 0.72, 0, 1);

  /// How long a message stays, and one with Undo.
  static const message = Duration(seconds: 3);
  static const undo = Duration(seconds: 6);

  /// [duration], or none when the system asks for reduced motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// The colors a vault can take. Each vault keeps one for good.
const List<Color> kVaultColors = [
  Color(0xFFF59E0B),
  Color(0xFF22D3A6),
  Color(0xFFF43F5E),
  Color(0xFFA78BFA),
  Color(0xFF38BDF8),
  Color(0xFFFB923C),
];

/// Brand-like tile colors for accounts.
const List<Color> kBrandColors = [
  Color(0xFF4285F4),
  Color(0xFF1652F0),
  Color(0xFFFF9900),
  Color(0xFF0061FF),
  Color(0xFF5865F2),
  Color(0xFFF6821F),
  Color(0xFFA259FF),
  Color(0xFFF0B90B),
  Color(0xFF611F69),
  Color(0xFF635BFF),
  Color(0xFF0070E0),
  Color(0xFF9146FF),
  Color(0xFF34D399),
  Color(0xFFF43F5E),
  Color(0xFF6366F1),
];

/// What [kVaultColors] are called, in the same order, for screen readers.
const List<String> kVaultColorNames = [
  'Amber',
  'Mint',
  'Rose',
  'Violet',
  'Sky',
  'Orange',
];

/// The place in [kVaultColors] of vault [id]: [chosen] when the user picked
/// one, otherwise the one its ID picks, the same across restarts.
int vaultColorIndex(String id, [int? chosen]) =>
    chosen ?? kVaultColors.indexOf(stableColor(id, kVaultColors));

/// The color of vault [id], or of the [chosen] place in the palette.
Color vaultColor(String id, [int? chosen]) =>
    kVaultColors[vaultColorIndex(id, chosen) % kVaultColors.length];

/// The color from [palette] that always belongs to [key].
Color stableColor(String key, List<Color> palette) {
  var hash = 0;
  for (final unit in key.codeUnits) {
    hash = (hash * 31 + unit) & 0x7FFFFFFF;
  }
  return palette[hash % palette.length];
}

/// Colors that stay the same in both themes.
abstract final class FixedColors {
  /// A QR code is always black on white, so every scanner reads it.
  static const qrPaper = Color(0xFFFFFFFF);
  static const qrInk = Color(0xFF000000);

  /// Dims the camera picture around the scan window.
  static const scrim = Color(0x4D000000);

  /// The rim of a monogram tile, and its letter on a light or a dark tile.
  static const tileRim = Color(0x2EFFFFFF);
  static const onLightTile = Color(0xEB14161C);
  static const onDarkTile = Color(0xFFFFFFFF);

  /// The grounds of the dark and light themes, and a line of text, for the
  /// theme previews in Settings, which show both themes at once.
  static const darkGround = Color(0xFF0A0B0E);
  static const lightGround = Color(0xFFF1F1F3);
  static const previewLine = Color(0x7380808C);

  /// An alpha mask that fades the backdrop engraving out from its corner.
  static const fade = [Color(0xFF000000), Color(0x80000000), Color(0x00000000)];
}
