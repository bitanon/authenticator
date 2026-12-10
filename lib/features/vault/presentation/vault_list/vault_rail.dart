import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/brand_mark.dart';
import '../../../settings/presentation/settings_screen.dart';
import '../vault_name_prompt.dart';
import 'vault_card.dart';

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
                (AppActions.settings, () => shell.open(settingsPage)),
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
