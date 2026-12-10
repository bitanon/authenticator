import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../vault/domain/vault.dart';

/// The open vault at the top of Settings, in its color: its name, how many
/// accounts it holds, when it was last backed up, Lock now and Back up.
class VaultSummary extends StatelessWidget {
  const VaultSummary({super.key, required this.vault});

  final VaultRecord vault;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final color = vaultColor(vault.id, vault.color);
    return Panel(
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topLeft,
            radius: 1.4,
            colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.lg,
            children: [
              _Heading(vault: vault, color: color),
              Row(
                spacing: Space.sm,
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: app.session.lock,
                      icon: Icon(AppActions.lock.icon.data),
                      label: Text(AppActions.lock.label),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => backUpOpenVault(context),
                      icon: Icon(AppActions.backUp.icon.data),
                      label: Text(AppActions.backUp.label),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.vault, required this.color});

  final VaultRecord vault;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final theme = context.theme;
    final backedUp = vault.backedUpAt;
    return Row(
      spacing: Space.md,
      children: [
        MonogramTile(text: vault.name, color: color, size: 52),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                container: true,
                header: true,
                child: Text(vault.name, style: theme.headline),
              ),
              Row(
                spacing: Space.xs,
                children: [
                  Icon(
                    AppIcon.success.data,
                    size: IconSizes.sm * 0.85,
                    color: theme.success,
                  ),
                  Flexible(
                    child: Text(
                      'Unlocked, ${countLabel(app.accounts.length, 'account')}',
                      style: theme.secondary,
                    ),
                  ),
                ],
              ),
              Text(
                backedUp == null
                    ? 'Never backed up'
                    : 'Backed up ${relativeTime(context, backedUp, app.now())}',
                style: theme.caption,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
