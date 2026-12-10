import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../models/vault_record.dart';
import '../actions.dart';
import '../overlays.dart';

/// Moves [vault] to Archived vaults once confirmed, and offers Undo.
Future<void> archiveVault(BuildContext context, VaultRecord vault) async {
  final app = AppScope.appOf(context);
  final root = Navigator.of(context, rootNavigator: true).context;
  final confirmed = await confirm(
    context,
    title: 'Archive ${vault.name}?',
    message:
        'It moves to Archived vaults with all its accounts, still encrypted, '
        'until you restore it or delete it forever. Archived vaults is in '
        'Settings.',
    action: AppActions.archiveVault.label,
  );
  if (!confirmed || !root.mounted) return;
  final archived = await runAction(
    root,
    () => app.vaultActions.archive(vault.id),
  );
  if (!archived || !root.mounted) return;
  showSnack(
    root,
    '${vault.name} archived',
    onAction: () => runAction(root, () => app.vaultActions.restore(vault.id)),
  );
}
