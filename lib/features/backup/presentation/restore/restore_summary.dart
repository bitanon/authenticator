import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/format.dart';
import '../../../../shared/forms.dart';
import '../../../../shared/overlays.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/basics.dart';
import '../../application/restore_entry.dart';
import 'restore_vault_tile.dart';

/// What the restore will do, and the button that does it.
class RestoreSummary extends StatelessWidget {
  const RestoreSummary({
    super.key,
    required this.backup,
    required this.modes,
    required this.picks,
    required this.onOpened,
  });

  final OpenedBackup backup;
  final Map<String, RestoreMode> modes;
  final Map<String, Set<String>?> picks;

  /// Called when a vault was unlocked on the way to restoring.
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final lines = [for (final entry in backup.entries) ?_line(entry)];
    return Panel(
      color: theme.surface2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          Text('Summary', style: theme.title),
          if (lines.isEmpty)
            Text('Nothing is chosen yet.', style: theme.secondary)
          else
            for (final line in lines) Text(line, style: theme.secondary),
          const SizedBox(height: Space.xs),
          BusyButton(
            label: 'Restore',
            icon: AppIcon.restoreBackup,
            onPressed: lines.isEmpty ? null : () => _restore(context),
          ),
        ],
      ),
    );
  }

  /// Merging and copying read the backup vault, and merging writes to
  /// this device's vault, so each must be unlocked first. Returns false
  /// when the user cancels.
  Future<bool> _unlockChosen(BuildContext context) async {
    for (final entry in backup.entries) {
      final mode = modes[entry.id];
      if (mode != RestoreMode.merge && mode != RestoreMode.copy) continue;
      if (!entry.isOpen) {
        if (!await unlockBackupVault(context, entry)) return false;
        onOpened();
      }
      if (!context.mounted) return false;
      if (mode == RestoreMode.merge && entry.needsLocalPassphrase) {
        if (!await unlockMergeTarget(context, entry)) return false;
        onOpened();
      }
      if (!context.mounted) return false;
    }
    return true;
  }

  String? _line(RestoreEntry entry) {
    final mode = modes[entry.id] ?? RestoreMode.skip;
    if (mode == RestoreMode.skip) return null;
    final chosen = picks[entry.id];
    final count = chosen == null
        ? (entry.isOpen ? 'every account' : 'all its accounts')
        : countLabel(chosen.length, 'account');
    return switch (mode) {
      RestoreMode.add => 'Add ${entry.name} with $count',
      RestoreMode.merge => 'Merge $count into ${entry.local?.name}',
      RestoreMode.copy => 'Add a copy of ${entry.name} with $count',
      RestoreMode.skip => null,
    };
  }

  Future<void> _restore(BuildContext context) async {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final root = Navigator.of(context, rootNavigator: true).context;
    if (!await _unlockChosen(context)) return;
    final result = await app.restores.applyRestore(backup, {
      for (final entry in backup.entries)
        entry.id: (mode: modes[entry.id]!, accountIds: picks[entry.id]),
    });
    shell.close('restore');
    if (!root.mounted) return;
    final duplicates = result.duplicates == 0
        ? ''
        : '. ${countLabel(result.duplicates, 'account')} '
              '${result.duplicates == 1 ? 'was' : 'were'} already there';
    showSnack(
      root,
      '${countLabel(result.vaults, 'vault')} restored$duplicates',
    );
  }
}
