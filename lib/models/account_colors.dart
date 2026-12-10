import 'package:material_ui/material_ui.dart' show Color;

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

/// The color from [palette] that always belongs to [key].
Color stableColor(String key, List<Color> palette) {
  var hash = 0;
  for (final unit in key.codeUnits) {
    hash = (hash * 31 + unit) & 0x7FFFFFFF;
  }
  return palette[hash % palette.length];
}
