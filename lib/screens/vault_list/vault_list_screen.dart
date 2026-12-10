import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../shared/actions.dart';
import '../../shared/app_icons.dart';
import '../../shared/layout.dart';
import '../../shared/prompts/vault_name_prompt.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/brand_bar.dart';
import '../../shared/widgets/brand_mark.dart';
import '../../shared/widgets/empty_state.dart';
import 'vault_card.dart';

/// The start screen on phones and mid-size windows: every vault in use,
/// then New vault. Restoring a backup is rare, so it opens from Settings
/// and the command palette.
class VaultListScreen extends StatelessWidget {
  const VaultListScreen({super.key});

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

/// The vault list beside the accounts on wide windows.
class VaultRail extends StatelessWidget {
  const VaultRail({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final theme = context.theme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.xl,
            Space.xl,
            Space.lg,
            Space.lg,
          ),
          child: Row(
            spacing: Space.sm,
            children: [
              const BrandMark(size: IconSizes.lg),
              Text('Bitanon', style: theme.headline),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            children: [
              for (final vault in app.vaults)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.sm),
                  child: VaultCard(
                    vault: vault,
                    dense: true,
                    selected: vault.id == shell.vaultId,
                    onTap: () => shell.selectVault(vault.id),
                  ),
                ),
            ],
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.xs,
            children: [
              for (final (action, run) in [
                (AppActions.newVault, () => newVault(context)),
                (AppActions.lock, app.session.lock),
                (
                  AppActions.settings,
                  () => shell.open(const AppPage.settings()),
                ),
              ])
                ListTile(
                  dense: true,
                  leading: Icon(action.icon.data),
                  title: Text(action.label),
                  onTap: run,
                ),
              Padding(
                padding: const EdgeInsets.all(Space.sm),
                child: Text(
                  'Press ${AppActions.palette.keys} to find anything',
                  style: theme.caption,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
