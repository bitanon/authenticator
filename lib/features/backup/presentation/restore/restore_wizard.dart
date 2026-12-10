import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../app/shell/shell_state.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/forms.dart';
import '../../../../shared/layout.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/pages.dart';
import '../../../unlock/presentation/credential_prompt.dart';
import '../../application/restore_entry.dart';
import '../../data/backup_file.dart';
import 'restore_summary.dart';
import 'restore_vault_tile.dart';

const restorePage = ShellPage('restore', _build);

Widget _build(BuildContext context) => const RestoreWizard();

/// Restores from a backup file on one page: choose the file, open it,
/// choose what to do with each vault and which accounts to bring, then
/// restore.
class RestoreWizard extends StatefulWidget {
  const RestoreWizard({super.key});

  @override
  State<RestoreWizard> createState() => _RestoreWizardState();
}

class _RestoreWizardState extends State<RestoreWizard> {
  OpenedBackup? _backup;

  /// Lets go of the auto-lock hold that the opened backup's keys keep.
  void Function()? _release;
  final _modes = <String, RestoreMode>{};

  /// The accounts chosen per vault, or null for all of them.
  final _picks = <String, Set<String>?>{};

  @override
  void dispose() {
    _backup?.dispose();
    _release?.call();
    super.dispose();
  }

  /// Opens a backup with the app's key when it was saved under the current
  /// passphrase, and otherwise asks for the passphrase it was saved under.
  Future<void> _choose() async {
    final app = AppScope.appOf(context);
    final file = await app.session.autoLock.whileAway(BackupFile.pick);
    if (file == null || !mounted) return;
    var opened = app.restores.openWithAppKey(file);
    if (opened == null) {
      // A backup that opens after the prompt closed, such as on a lock, has
      // no one to wipe its key, so it is wiped here.
      var waiting = true;
      try {
        await askPassphrase(
          context,
          title: 'Open the backup',
          message: app.hasPassphrase
              ? 'Enter the passphrase Bitanon had when this backup was saved.'
              : 'Enter the passphrase Bitanon had when this backup was saved. '
                    'It becomes your passphrase on this device.',
          action: 'Open',
          onSubmit: (passphrase) async {
            final result = await app.restores.openWithPassphrase(
              file,
              passphrase,
            );
            if (!waiting) return result.dispose();
            opened?.dispose();
            opened = result;
          },
        );
      } finally {
        waiting = false;
      }
    }
    final backup = opened;
    if (backup == null) return;
    if (!mounted) return backup.dispose();
    // The key and accounts it holds lock with the app.
    _release ??= app.session.autoLock.hold();
    setState(() {
      _backup?.dispose();
      _backup = backup;
      for (final entry in backup.entries) {
        _modes[entry.id] = entry.modes.first;
        _picks[entry.id] = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final backup = _backup;
    return BackPage(
      title: 'Restore from backup',
      subtitle: backup == null ? null : 'Choose what to restore',
      child: backup == null
          ? EmptyState(
              icon: AppIcon.restoreBackup,
              title: 'Choose a backup file',
              message:
                  'Choose a .anon file saved from Bitanon. Nothing changes '
                  'until you decide which vaults and accounts to restore.',
              action: BusyButton(
                label: 'Choose a file',
                icon: AppIcon.fileImport,
                onPressed: _choose,
              ),
            )
          : ListView(
              children: [
                ResponsiveBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.md,
                    children: [
                      for (final entry in backup.entries)
                        RestoreVaultTile(
                          entry: entry,
                          mode: _modes[entry.id]!,
                          picks: _picks[entry.id],
                          onMode: (mode) =>
                              setState(() => _modes[entry.id] = mode),
                          onPicks: (picks) =>
                              setState(() => _picks[entry.id] = picks),
                        ),
                      RestoreSummary(
                        backup: backup,
                        modes: _modes,
                        picks: _picks,
                      ),
                      const SizedBox(height: Space.xl),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
