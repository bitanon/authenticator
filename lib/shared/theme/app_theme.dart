import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';

/// The app's design tokens for the current brightness: `context.theme`.
extension AppThemeContext on BuildContext {
  AppTheme get theme => Theme.of(this).extension<AppTheme>()!;
}

/// Colors and text styles, in dark and light. Stock Material widgets get
/// theirs from `AppTheme.material`.
@immutable
class AppTheme extends ThemeExtension<AppTheme> {
  const AppTheme._(this.dark);

  static const darkTheme = AppTheme._(true);
  static const lightTheme = AppTheme._(false);

  final bool dark;

  Color _pick(int darkValue, int lightValue) =>
      Color(dark ? darkValue : lightValue);

  // Surfaces and text.
  Color get bg => _pick(0xFF0A0B0E, 0xFFF1F1F3);
  Color get surface => _pick(0xFF15171D, 0xFFFFFFFF);
  Color get surface2 => _pick(0xFF1C1F27, 0xFFF6F6F8);
  Color get border => _pick(0x14FFFFFF, 0x140F0F14);
  Color get borderHi => _pick(0x24FFFFFF, 0x240F0F14);
  Color get text => _pick(0xFFF4F4F2, 0xFF16181D);
  Color get muted => _pick(0xC2F4F4F2, 0xC216181D);
  Color get dim => _pick(0x94F4F4F2, 0xA816181D);

  // Amber accent.
  Color get accent => const Color(0xFFF59E0B);
  Color get accentHi => const Color(0xFFF8B648);
  Color get accentText => _pick(0xFFF59E0B, 0xFFA15C07);
  Color get onAccent => _pick(0xFF0A0B0E, 0xFF16181D);
  Color get accentSoft => _pick(0x29F59E0B, 0x24F59E0B);

  /// Countdown rings, focus lines and the unlock seal's index.
  Color get ring => _pick(0xFFF59E0B, 0xFFD97706);
  Color get tick => _pick(0x24FFFFFF, 0x2416181D);
  Color get tickHi => _pick(0x52FFFFFF, 0x4D16181D);

  // States.
  Color get remind => _pick(0xFF2B241B, 0xFFFEF5E7);
  Color get remindLine => _pick(0x4DF59E0B, 0x59D97706);
  Color get selected => _pick(0xFF221F1C, 0xFFFFF9F0);
  Color get selectedLine => _pick(0x99F59E0B, 0x99D97706);
  Color get danger => _pick(0xFFF0556B, 0xFFC8283F);
  Color get dangerLine => _pick(0x73F0556B, 0x73C8283F);
  Color get onDanger => _pick(0xFF0A0B0E, 0xFFFFFFFF);
  Color get success => _pick(0xFF34D399, 0xFF1F9D6B);

  // Backdrop and glow.
  /// The page glow in [color]: strong in its corner, faint halfway out.
  List<Color> glow(Color color) => [
    color.withAlpha(dark ? 0x26 : 0x1C),
    color.withAlpha(dark ? 0x0D : 0x09),
    color.withAlpha(0),
  ];
  Color get glowCool => _pick(0x1494A3B8, 0x1A64748B);

  /// The fine curves engraved on the first-run page.
  Color get etch => _pick(0x2EF59E0B, 0x29D97706);
  Color get fabGlow => _pick(0x4DF59E0B, 0x40D97706);
  Color get scrim => const Color(0x8C000000);

  Gradient get accentGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [accentHi, accent],
  );

  // Text styles.

  /// Geist, except in the Windows app, which uses the system's Segoe UI:
  /// Flutter draws text there without ClearType, which makes Geist's wide
  /// letters look stretched beside other Windows apps. Codes keep Geist Mono.
  static final sans = !kIsWeb && defaultTargetPlatform == TargetPlatform.windows
      ? 'Segoe UI'
      : 'Geist';
  static const monoFamily = 'Geist Mono';

  TextStyle _style(
    double size,
    FontWeight weight,
    Color color, {
    double height = 1.3,
    double spacing = 0,
  }) => TextStyle(
    fontFamily: sans,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: spacing,
  );

  /// Page titles, such as the vault name.
  TextStyle get display =>
      _style(30, FontWeight.w700, text, height: 1.1, spacing: -0.9);

  /// Section and prompt titles.
  TextStyle get headline =>
      _style(20, FontWeight.w700, text, height: 1.2, spacing: -0.3);

  /// Row titles.
  TextStyle get title => _style(15, FontWeight.w700, text);

  /// Running text.
  TextStyle get body => _style(15, FontWeight.w400, muted, height: 1.45);

  /// Emphasized small text, such as buttons and counts.
  TextStyle get label => _style(14, FontWeight.w600, text);

  /// Supporting text under a title.
  TextStyle get secondary => _style(13, FontWeight.w400, muted, height: 1.35);

  /// Hints and fine print.
  TextStyle get caption => _style(12.5, FontWeight.w500, dim, height: 1.35);

  /// Codes and other figures that line up, at [size].
  TextStyle mono(double size, {Color? color}) => TextStyle(
    fontFamily: monoFamily,
    fontSize: size,
    fontWeight: FontWeight.w600,
    color: color ?? text,
    height: 1.1,
    letterSpacing: size * 0.06,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// A code in a list row.
  TextStyle get code => mono(28);

  @override
  AppTheme copyWith({bool? dark}) =>
      (dark ?? this.dark) ? darkTheme : lightTheme;

  @override
  AppTheme lerp(AppTheme? other, double t) =>
      other == null || t < 0.5 ? this : other;

  @override
  bool operator ==(Object other) => other is AppTheme && other.dark == dark;

  @override
  int get hashCode => dark.hashCode;
}
