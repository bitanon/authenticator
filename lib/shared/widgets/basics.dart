import 'package:material_ui/material_ui.dart';

import '../actions.dart';
import '../app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// A square icon button on a card surface, used in headers and rows.
class IconSquareButton extends StatelessWidget {
  const IconSquareButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.size = 48,
  });

  /// A button for [action], with its icon and its shortcut in the tooltip.
  IconSquareButton.action(
    AppAction action, {
    Key? key,
    required VoidCallback? onPressed,
    Color? color,
  }) : this(
         key: key,
         icon: action.icon,
         tooltip: action.tooltip,
         onPressed: onPressed,
         color: color,
       );

  final AppIcon icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: Size.square(size),
        backgroundColor: theme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
          side: BorderSide(color: theme.borderHi),
        ),
      ),
      icon: Icon(icon.data, size: IconSizes.md, color: color ?? theme.muted),
    );
  }
}

/// A softly tinted round well holding an icon.
class IconWell extends StatelessWidget {
  const IconWell({super.key, required this.icon, this.size = 40, this.color});

  final AppIcon icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.theme.accentText;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(icon.data, size: size * 0.5, color: tint),
    );
  }
}

/// A round tile in [color] with the first letter of [text], for account
/// brands and vaults.
class MonogramTile extends StatelessWidget {
  const MonogramTile({
    super.key,
    required this.text,
    required this.color,
    this.size = 42,
  });

  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final light = color.computeLuminance() > 0.4;
    final trimmed = text.trim();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: FixedColors.tileRim),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.28),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
          style: TextStyle(
            fontFamily: AppTheme.sans,
            fontSize: size * 0.43,
            fontWeight: FontWeight.w700,
            height: 1,
            color: light ? FixedColors.onLightTile : FixedColors.onDarkTile,
          ),
        ),
      ),
    );
  }
}

/// A card: the surface color, a fine border and large corners.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Space.lg),
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Semantics(
      container: true,
      child: Material(
        color: color ?? theme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(color: borderColor ?? theme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// The heading of a group of rows.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.xs,
        Space.xl,
        Space.xs,
        Space.sm,
      ),
      child: Semantics(
        container: true,
        header: true,
        child: Text(text, style: theme.label.copyWith(color: theme.muted)),
      ),
    );
  }
}

/// A labelled single choice.
class ChoiceField<T> extends StatelessWidget {
  const ChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Semantics(
      // One group, introduced by its label.
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          Text(label, style: theme.label.copyWith(color: theme.muted)),
          SegmentedButton<T>(
            showSelectedIcon: false,
            segments: [
              for (final MapEntry(:key, value: text) in options.entries)
                ButtonSegment(value: key, label: Text(text)),
            ],
            selected: {value},
            onSelectionChanged: switch (onChanged) {
              final onChanged? => (selection) => onChanged(selection.first),
              null => null,
            },
          ),
        ],
      ),
    );
  }
}
