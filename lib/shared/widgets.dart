import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A scaffold with the app's full-page background gradient.
class GradientScaffold extends StatelessWidget {
  final Widget child;
  final double? maxWidth;

  const GradientScaffold({super.key, required this.child, this.maxWidth});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final width = maxWidth;
    return Scaffold(
      backgroundColor: theme.bg,
      body: SizedBox.expand(
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: theme.bgGradient),
          child: SafeArea(
            minimum: EdgeInsets.only(bottom: navigationInset(context)),
            child: width == null
                ? child
                : Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: width),
                      child: SizedBox(width: double.infinity, child: child),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// A pushed screen: back button, title, optional subtitle and trailing
/// [action], and a flexible body.
class BackPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;
  final Widget child;

  const BackPage({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return GradientScaffold(
      maxWidth: 760,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
            child: Row(
              children: [
                IconSquareButton(
                  icon: Icons.chevron_left,
                  tooltip: 'Back',
                  iconColor: theme.text,
                  onTap: () => Navigator.pop(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: theme.ui(
                          size: 20,
                          weight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                      if (subtitle case final subtitle?) ...[
                        const SizedBox(height: 2),
                        Text(subtitle, style: theme.caption),
                      ],
                    ],
                  ),
                ),
                ?action,
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Bottom edge reserved for system navigation while the keyboard is closed.
double navigationInset(BuildContext context) {
  if (MediaQuery.viewInsetsOf(context).bottom > 0) return 0;
  return math.max(
    MediaQuery.viewPaddingOf(context).bottom,
    MediaQuery.systemGestureInsetsOf(context).bottom,
  );
}

/// A small square icon button used in headers and rows.
class IconSquareButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;
  final double size;

  const IconSquareButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        fixedSize: Size.square(size),
        backgroundColor: theme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.borderHi),
        ),
      ),
      icon: Icon(icon, size: 20, color: iconColor ?? theme.muted),
    );
  }
}

/// A rounded, softly tinted square holding an icon. Used in option rows,
/// headers and info cards.
class IconWell extends StatelessWidget {
  final IconData icon;
  final double size;
  final double radius;
  final Color? color;

  const IconWell({
    super.key,
    required this.icon,
    this.size = 44,
    this.radius = 13,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.theme.accent;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.5, color: tint),
    );
  }
}

/// A rounded tile showing a colored background with a single monogram letter.
///
/// Used for account brands and for vault identity. The foreground flips to a
/// dark ink on light backgrounds so the letter stays legible.
class MonogramTile extends StatelessWidget {
  final String text;
  final Color color;
  final double size;
  final double radius;

  const MonogramTile({
    super.key,
    required this.text,
    required this.color,
    this.size = 44,
    this.radius = 13,
  });

  @override
  Widget build(BuildContext context) {
    final light = 0.299 * color.r + 0.587 * color.g + 0.114 * color.b > 0.62;
    final trimmed = text.trim();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: light ? color : Color.lerp(color, Colors.black, 0.10),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.20),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      alignment: Alignment.center,
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          color: light ? const Color(0xEB14161C) : Colors.white,
          height: 1,
        ),
      ),
    );
  }
}

/// A labelled single-choice segmented control.
class ChoiceField<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const ChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          label,
          style: theme.ui(
            size: 12.5,
            weight: FontWeight.w600,
            color: theme.muted,
          ),
        ),
        SegmentedButton<T>(
          showSelectedIcon: false,
          segments: [
            for (final MapEntry(:key, value: text) in options.entries)
              ButtonSegment(value: key, label: Text(text)),
          ],
          selected: {value},
          onSelectionChanged: (selection) => onChanged(selection.first),
        ),
      ],
    );
  }
}
