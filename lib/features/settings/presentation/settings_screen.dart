import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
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

/// One settings page: the vault on screen first, when it is open, then the
/// settings for every vault. Opened from the vault list, it shows only the
/// ones for every vault. With no vault in use, as on first run, it leaves
/// out Security, which has nothing to lock.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shown = AppScope.shellOf(context).vaultId;
    final vault = switch (app.session.record) {
      final open? when open.id == shown => open,
      _ => null,
    };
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
                if (app.hasVaults) ...[
                  const SectionLabel('Security'),
                  const SecuritySection(),
                ],
                const SectionLabel('Appearance'),
                const AppearanceSection(),
                const SectionLabel('Backup'),
                const BackupSection(),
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
