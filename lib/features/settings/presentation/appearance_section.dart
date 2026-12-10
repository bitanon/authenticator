import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';

/// The theme, as three previews: the system's, light and dark.
class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  static const _names = {
    ThemeMode.system: 'System',
    ThemeMode.light: 'Light',
    ThemeMode.dark: 'Dark',
  };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return Panel(
      padding: const EdgeInsets.all(Space.md),
      child: Row(
        spacing: Space.sm,
        children: [
          for (final MapEntry(key: mode, value: name) in _names.entries)
            Expanded(
              child: _ThemeTile(
                mode: mode,
                name: name,
                selected: app.settings.theme == mode,
                onTap: () => runAction(
                  context,
                  () => app.updateSettings(app.settings.copyWith(theme: mode)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.mode,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.md),
      side: BorderSide(
        color: selected ? theme.ring : Colors.transparent,
        width: 2,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: '$name theme',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Space.xs * 1.5),
            child: Column(
              spacing: Space.sm,
              children: [
                _Preview(mode),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: Space.xs,
                  children: [
                    if (selected)
                      Icon(
                        AppIcon.success.data,
                        size: IconSizes.sm * 0.85,
                        color: theme.accentText,
                      ),
                    Flexible(child: Text(name, style: theme.label)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small picture of the app in [mode]: a split one for the system's.
class _Preview extends StatelessWidget {
  const _Preview(this.mode);

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    const dark = FixedColors.darkGround;
    const light = FixedColors.lightGround;
    Widget line(double width) => FractionallySizedBox(
      widthFactor: width,
      child: Container(
        height: Space.sm,
        decoration: BoxDecoration(
          color: FixedColors.previewLine,
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
      ),
    );
    return Container(
      height: Space.xxl * 2,
      padding: const EdgeInsets.all(Space.sm),
      decoration: BoxDecoration(
        color: switch (mode) {
          ThemeMode.light => light,
          _ => dark,
        },
        gradient: mode == ThemeMode.system
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [light, light, dark, dark],
                stops: [0, 0.5, 0.5, 1],
              )
            : null,
        borderRadius: BorderRadius.circular(Radii.sm * 0.75),
        border: Border.all(color: context.theme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.xs,
        children: [
          FractionallySizedBox(
            widthFactor: 0.4,
            child: Container(
              height: Space.sm,
              decoration: BoxDecoration(
                color: context.theme.accent,
                borderRadius: BorderRadius.circular(Radii.pill),
              ),
            ),
          ),
          line(1),
          line(0.7),
        ],
      ),
    );
  }
}
