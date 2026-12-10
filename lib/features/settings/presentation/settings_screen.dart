import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/layout.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/pages.dart';
import 'about_section.dart';
import 'appearance_section.dart';
import 'backup_section.dart';
import 'security_section.dart';
import 'vault_section.dart';

const settingsPage = ShellPage('settings', _build);

Widget _build(BuildContext context) => const SettingsScreen();

/// One settings page: the settings of the vault on screen first, when it
/// is open, then the ones for every vault. Opened from the vault list, it
/// shows only the ones for every vault. With no vault in use, as on first
/// run, it leaves out Security, which has nothing to lock.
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
                  SectionLabel('This vault: ${vault.name}'),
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

/// The rows of a settings section on one card.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(vertical: Space.xs),
    child: Column(children: children),
  );
}
