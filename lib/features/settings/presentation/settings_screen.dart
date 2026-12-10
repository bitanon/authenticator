import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/actions.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/layout.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/pages.dart';
import 'about_section.dart';
import 'appearance_section.dart';
import 'backup_section.dart';
import 'keyboard_section.dart';
import 'security_section.dart';
import 'vault_section.dart';
import 'vault_summary.dart';

const settingsPage = ShellPage('settings', _build);

Widget _build(BuildContext context) => const SettingsScreen();

/// One settings page: the vault on screen first, when there is one, then
/// the settings for the whole app. While the app is locked, as on first
/// run, it shows only Appearance, Keyboard and About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final vault = selectedVault(context);
    return BackPage(
      title: 'Settings',
      child: ListView(
        children: [
          ResponsiveBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (vault != null) ...[
                  const SizedBox(height: Space.sm),
                  VaultSummary(vault: vault),
                  const SectionLabel('This vault'),
                  VaultSection(vault: vault),
                ],
                if (app.isUnlocked) ...[
                  const SectionLabel('Security'),
                  const SecuritySection(),
                  const SectionLabel('Backup'),
                  const BackupSection(),
                ],
                const SectionLabel('Appearance'),
                const AppearanceSection(),
                if (hasKeyboardShortcuts) ...[
                  const SectionLabel('Keyboard'),
                  const KeyboardSection(),
                ],
                const SectionLabel('About'),
                const AboutSection(),
                const SizedBox(height: Space.xl),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The rows of a settings section on one card, with a line between rows.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(vertical: Space.xs),
    child: Column(
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0)
            const Divider(
              indent: Space.lg + SettingIcon.size + Space.md,
              endIndent: Space.lg,
            ),
          child,
        ],
      ],
    ),
  );
}

/// A row that runs [action], with its icon and label, an optional
/// [subtitle] and the [value] it shows. [plain] suits an action that takes
/// something away.
class ActionRow extends StatelessWidget {
  const ActionRow(
    this.action, {
    super.key,
    required this.onTap,
    this.subtitle,
    this.value,
    this.plain = false,
  });

  final AppAction action;
  final VoidCallback onTap;
  final String? subtitle;
  final String? value;
  final bool plain;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: SettingIcon(action.icon, plain: plain),
    title: Text(action.label),
    subtitle: switch (subtitle) {
      final text? => Text(text),
      null => null,
    },
    trailing: SettingTrailing(value: value),
    onTap: onTap,
  );
}

/// A settings row's icon on a tinted tile, or on a plain one for an action
/// that takes something away, such as Archive vault.
class SettingIcon extends StatelessWidget {
  const SettingIcon(this.icon, {super.key, this.plain = false});

  static const double size = Space.xxl;

  final AppIcon icon;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: plain ? theme.surface2 : theme.accentSoft,
        borderRadius: BorderRadius.circular(Radii.sm * 0.75),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon.data,
        size: IconSizes.sm,
        color: plain ? theme.muted : theme.accentText,
      ),
    );
  }
}

/// The end of a row that opens something: its current [value] or a
/// [swatch], then a chevron.
class SettingTrailing extends StatelessWidget {
  const SettingTrailing({super.key, this.value, this.swatch});

  final String? value;
  final Widget? swatch;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Space.sm,
      children: [
        if (value case final value?)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Space.xxl * 5),
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.secondary.copyWith(fontSize: 14),
            ),
          ),
        ?swatch,
        Icon(AppIcon.forward.data, color: theme.dim),
      ],
    );
  }
}
