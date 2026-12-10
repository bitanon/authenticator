import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'page_transitions.dart';
import 'tokens.dart';

/// Styles the stock Material widgets with the app's tokens, so screens use
/// FilledButton, OutlinedButton, TextField, ListTile and the like directly.
extension MaterialTheme on AppTheme {
  ThemeData get material {
    final brightness = dark ? Brightness.dark : Brightness.light;
    WidgetStateProperty<BorderSide?> outline(BorderSide rest) =>
        WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? BorderSide(color: ring, width: 2)
              : rest,
        );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.md),
    );
    final fieldShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.sm),
    );
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
          borderSide: BorderSide(color: color, width: width),
        );
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: brightness,
        ).copyWith(
          primary: accent,
          onPrimary: onAccent,
          secondary: accent,
          onSecondary: onAccent,
          error: danger,
          surface: surface,
          onSurface: text,
          onSurfaceVariant: muted,
          surfaceContainerHighest: surface2,
          outline: borderHi,
          outlineVariant: border,
        );
    return ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: AppTheme.sans,
      scaffoldBackgroundColor: bg,
      canvasColor: surface,
      extensions: [this],
      focusColor: accent.withValues(alpha: 0.24),
      hoverColor: text.withValues(alpha: 0.05),
      iconTheme: IconThemeData(color: text, size: IconSizes.md),
      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const SlideFadeTransitions(),
        },
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: ring,
        selectionColor: accent.withValues(alpha: 0.3),
        selectionHandleColor: ring,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          disabledBackgroundColor: surface2,
          disabledForegroundColor: dim,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: Space.lg),
          textStyle: label.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          iconSize: IconSizes.sm,
          shape: buttonShape,
        ).copyWith(side: outline(BorderSide.none)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: text,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: Space.lg),
          textStyle: label.copyWith(fontSize: 15),
          iconSize: IconSizes.sm,
          shape: buttonShape,
        ).copyWith(side: outline(BorderSide(color: borderHi))),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accentText,
          minimumSize: const Size(48, 44),
          textStyle: label,
          shape: fieldShape,
        ).copyWith(side: outline(BorderSide.none)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: muted,
          minimumSize: const Size.square(44),
          shape: fieldShape,
        ).copyWith(side: outline(BorderSide.none)),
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
          textStyle: WidgetStatePropertyAll(label.copyWith(fontSize: 13.5)),
          side: outline(BorderSide(color: border)),
          shape: WidgetStatePropertyAll(fieldShape),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: label.copyWith(color: muted),
        hintStyle: body.copyWith(color: dim),
        helperStyle: caption,
        helperMaxLines: 3,
        errorStyle: caption.copyWith(color: danger),
        errorMaxLines: 3,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Space.lg,
          vertical: Space.lg,
        ),
        border: field(border),
        enabledBorder: field(borderHi),
        focusedBorder: field(ring, 2),
        errorBorder: field(danger),
        focusedErrorBorder: field(danger, 2),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.lg),
        minVerticalPadding: Space.md,
        horizontalTitleGap: Space.md,
        iconColor: muted,
        textColor: text,
        titleTextStyle: label.copyWith(fontSize: 15),
        subtitleTextStyle: secondary,
        leadingAndTrailingTextStyle: caption,
        selectedColor: text,
        selectedTileColor: selected,
        shape: buttonShape,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onAccent : dim,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? accent : surface2,
        ),
        trackOutlineColor: WidgetStatePropertyAll(borderHi),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? accent : null,
        ),
        checkColor: WidgetStatePropertyAll(onAccent),
        side: BorderSide(color: dim, width: 1.5),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        barrierColor: scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(color: borderHi),
        ),
        titleTextStyle: headline,
        contentTextStyle: body,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: scrim,
        showDragHandle: true,
        dragHandleColor: borderHi,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(Radii.sheet),
          ),
          side: BorderSide(color: border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? surface2 : text,
        contentTextStyle: label.copyWith(color: dark ? text : surface),
        actionTextColor: dark ? accent : accentHi,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
          side: BorderSide(color: borderHi),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: Motion.slow,
        textStyle: caption.copyWith(color: bg),
        decoration: BoxDecoration(
          color: text,
          borderRadius: BorderRadius.circular(Space.sm),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface2,
        surfaceTintColor: Colors.transparent,
        textStyle: label,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
          side: BorderSide(color: borderHi),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface2),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.sm),
              side: BorderSide(color: borderHi),
            ),
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: ring,
        linearTrackColor: surface2,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(borderHi),
        radius: const Radius.circular(Radii.pill),
      ),
    );
  }
}
