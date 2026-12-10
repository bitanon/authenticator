import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/overlays.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../backup/presentation/backup_actions.dart';
import '../../domain/vault.dart';

/// Shown while [vault] has changes that no backup holds yet. Dismissing it
/// holds until the next change.
class BackupBanner extends StatelessWidget {
  const BackupBanner({super.key, required this.vault});

  final VaultRecord vault;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final app = AppScope.appOf(context);
    return Panel(
      color: theme.remind,
      borderColor: theme.remindLine,
      padding: const EdgeInsets.fromLTRB(
        Space.md,
        Space.sm,
        Space.xs,
        Space.sm,
      ),
      child: Row(
        spacing: Space.md,
        children: [
          const IconWell(icon: AppIcon.backup, size: 36),
          Expanded(
            child: Text(
              'This vault changed since the last backup.',
              style: theme.secondary.copyWith(color: theme.text),
            ),
          ),
          TextButton(
            onPressed: () => backUpAllVaults(context),
            child: const Text('Back up'),
          ),
          IconButton(
            tooltip: 'Dismiss until the next change',
            icon: Icon(AppIcon.close.data),
            onPressed: () => runAction(
              context,
              () => app.backups.dismissReminder(vault.id),
            ),
          ),
        ],
      ),
    );
  }
}
