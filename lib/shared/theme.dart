import 'package:material_ui/material_ui.dart';

// Design tokens for Bitanon Authenticator, ported from the design handoff.
// Stock Material widgets pick up their styling from [AppTheme.material], so
// screens use FilledButton, OutlinedButton, TextField and the like directly.

/// User-selectable accent colors (first is the default amber).
const List<Color> kAccentOptions = [
  Color(0xFFF59E0B),
  Color(0xFF6366F1),
  Color(0xFF22D3A6),
  Color(0xFF34D399),
  Color(0xFFF43F5E),
];

/// How the per-account countdown is rendered.
enum CountdownStyle { logo, border, ring, bar }

/// The app's design tokens for the current theme: `context.theme`.
extension AppThemeContext on BuildContext {
  AppTheme get theme => Theme.of(this).extension<AppTheme>()!;
}

/// Resolved colors, typography and shape for the current appearance settings.
class AppTheme extends ThemeExtension<AppTheme> {
  final bool dark;
  final Color accent;
  final CountdownStyle countdown;
  static const double radius = 22;

  const AppTheme({
    this.dark = true,
    this.accent = const Color(0xFFF59E0B),
    this.countdown = CountdownStyle.logo,
  });

  @override
  AppTheme copyWith({bool? dark, Color? accent, CountdownStyle? countdown}) =>
      AppTheme(
        dark: dark ?? this.dark,
        accent: accent ?? this.accent,
        countdown: countdown ?? this.countdown,
      );

  @override
  AppTheme lerp(AppTheme? other, double t) =>
      other == null || t < 0.5 ? this : other;

  @override
  bool operator ==(Object other) =>
      other is AppTheme &&
      other.dark == dark &&
      other.accent == accent &&
      other.countdown == countdown;

  @override
  int get hashCode => Object.hash(dark, accent, countdown);

  // ── Accent derivatives ──────────────────────────────────────
  /// accent @ 16% - soft fills (chips, icon wells).
  Color get accentSoft => accent.withValues(alpha: 0.16);

  /// accent mixed 75% with white - gradient top stop on buttons.
  Color get accentHi => Color.lerp(Colors.white, accent, 0.75)!;

  // ── Surfaces & text ─────────────────────────────────────────
  Color get bg => dark ? const Color(0xFF0A0B0E) : const Color(0xFFF1F1F3);
  Color get surface => dark ? const Color(0xFF15171D) : const Color(0xFFFFFFFF);
  Color get surface2 =>
      dark ? const Color(0xFF1C1F27) : const Color(0xFFF6F6F8);
  Color get border => dark
      ? Colors.white.withValues(alpha: 0.08)
      : const Color(0xFF0F0F14).withValues(alpha: 0.08);
  Color get borderHi => dark
      ? Colors.white.withValues(alpha: 0.14)
      : const Color(0xFF0F0F14).withValues(alpha: 0.14);
  Color get text => dark ? const Color(0xFFF4F4F2) : const Color(0xFF16181D);
  Color get muted => text.withValues(alpha: 0.76);
  Color get dim => text.withValues(alpha: dark ? 0.58 : 0.66);

  static const Color danger = Color(0xFFF0556B);
  static const Color success = Color(0xFF34D399);

  /// Text color that sits on top of the accent (buttons, FAB, selected segs).
  Color get onAccent =>
      accent.computeLuminance() > 0.179 ? Colors.black : Colors.white;

  /// A soft accent in the upper left fading into a cool neutral.
  Gradient get bgGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.lerp(bg, accent, dark ? 0.035 : 0.025)!,
      bg,
      Color.lerp(bg, const Color(0xFF8295C5), dark ? 0.035 : 0.045)!,
    ],
    stops: const [0, 0.52, 1],
  );

  /// Vertical accent gradient for primary buttons / FAB.
  Gradient get accentGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [accentHi, accent],
  );

  // ── Radii derived from base radius ──────────────────────────
  double get buttonRadius => radius * 0.8;
  double get tileRadius => radius * 0.5;

  // ── Typography ──────────────────────────────────────────────
  TextStyle ui({
    double size = 15,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double height = 1.2,
    double letterSpacing = 0,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color ?? text,
    height: height,
    letterSpacing: letterSpacing,
  );

  TextStyle mono({
    double size = 15,
    FontWeight weight = FontWeight.w600,
    Color? color,
    double letterSpacing = 0,
    double height = 1.2,
  }) => TextStyle(
    fontFamily: 'monospace',
    fontSize: size,
    fontWeight: weight,
    color: color ?? text,
    letterSpacing: letterSpacing,
    height: height,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// Row and list titles.
  TextStyle get title => ui(size: 16, weight: FontWeight.w600);

  /// Emphasized small text, such as counts and section labels.
  TextStyle get label => ui(size: 14, weight: FontWeight.w600);

  /// Supporting text under a title.
  TextStyle get secondary => ui(size: 13, color: muted);

  /// Hints and fine print.
  TextStyle get caption => ui(size: 12.5, color: dim);

  BoxDecoration cardDecoration({Color? fill, Color? outline}) => BoxDecoration(
    color: fill ?? surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: outline ?? border),
  );

  /// Material theme that styles stock widgets with these tokens.
  ThemeData get material {
    final brightness = dark ? Brightness.dark : Brightness.light;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(buttonRadius),
    );
    OutlineInputBorder outline(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );
    return ThemeData(
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
      ).copyWith(primary: accent, onPrimary: onAccent, error: danger),
      extensions: [this],
      iconTheme: IconThemeData(color: text, size: 22),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.3),
        selectionHandleColor: accent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          disabledBackgroundColor: surface2,
          disabledForegroundColor: muted,
          minimumSize: const Size(64, 54),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          iconSize: 20,
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: text,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          iconSize: 20,
          side: BorderSide(color: borderHi),
          shape: buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? accent : surface2,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? onAccent : muted,
          ),
          textStyle: WidgetStatePropertyAll(
            ui(size: 13.5, weight: FontWeight.w600),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: ui(size: 14, weight: FontWeight.w600, color: muted),
        hintStyle: ui(size: 15.5, color: dim),
        errorStyle: ui(size: 12.5, color: danger),
        errorMaxLines: 3,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 16,
        ),
        border: outline(border),
        enabledBorder: outline(border),
        focusedBorder: outline(accent),
        errorBorder: outline(danger),
        focusedErrorBorder: outline(danger),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        titleTextStyle: ui(size: 17, weight: FontWeight.w700),
        contentTextStyle: ui(size: 14, height: 1.45, color: muted),
      ),
    );
  }
}

/// Holds mutable app appearance settings and notifies listeners on change.
class ThemeController extends ChangeNotifier {
  AppTheme _theme = const AppTheme();
  AppTheme get theme => _theme;

  void setDark(bool v) => _update(_theme.copyWith(dark: v));
  void setAccent(Color c) => _update(_theme.copyWith(accent: c));
  void setCountdown(CountdownStyle c) => _update(_theme.copyWith(countdown: c));

  void _update(AppTheme next) {
    _theme = next;
    notifyListeners();
  }
}

/// The color from [palette] that always belongs to the same [key], so a brand
/// or a vault keeps its identity across screens and restarts.
Color stableColor(String key, List<Color> palette) {
  var h = 0;
  for (final u in key.codeUnits) {
    h = (h * 31 + u) & 0x7FFFFFFF;
  }
  return palette[h % palette.length];
}
