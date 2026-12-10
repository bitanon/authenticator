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

/// One settings page: the open vault's settings first, then the ones for
/// every vault.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vault = AppScope.appOf(context).session.record;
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
                const SectionLabel('Security'),
                const SecuritySection(),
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
