import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/layout.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../brand_bar.dart';
import '../vault_name_prompt.dart';
import 'vault_card.dart';

/// The start screen on phones and mid-size windows: every vault in use,
/// then New vault. Restoring a backup is rare, so it opens from Settings
/// and the command palette.
class VaultsScreen extends StatelessWidget {
  const VaultsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final theme = context.theme;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: Space.md),
      children: [
        ResponsiveBody(
          maxWidth: 560,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.md,
            children: [
              const BrandBar(),
              Semantics(
                container: true,
                header: true,
                child: Text('Vaults', style: theme.display),
              ),
              const SizedBox(height: Space.xs),
              if (app.vaults.isEmpty)
                const EmptyState(
                  icon: AppIcon.vault,
                  title: 'No vaults in use',
                  message:
                      'Create one, or restore one from Archived vaults in '
                      'Settings.',
                  inline: true,
                ),
              for (final vault in app.vaults)
                VaultCard(
                  vault: vault,
                  onTap: () => shell.selectVault(vault.id),
                ),
              const SizedBox(height: Space.sm),
              FilledButton.icon(
                icon: Icon(AppActions.newVault.icon.data),
                label: Text(AppActions.newVault.label),
                onPressed: () => newVault(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
