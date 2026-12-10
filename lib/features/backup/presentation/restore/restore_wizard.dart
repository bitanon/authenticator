import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../app/shell/shell_state.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/errors.dart';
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

/// Restores from a backup file on one page: choose the file, unlock it,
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

  Future<void> _choose() async {
    final app = AppScope.appOf(context);
    final file = await app.session.autoLock.whileAway(BackupFile.pick);
    if (file == null || !mounted) return;
    OpenedBackup? opened;
    // A backup that opens after the prompt closed, such as on a lock, has
    // no one to wipe its keys, so it is wiped here.
    var waiting = true;
    void keep(OpenedBackup result) {
      if (!waiting) return result.dispose();
      opened?.dispose();
      opened = result;
    }

    try {
      opened = await app.restores.openBackup(file.text);
    } on AppError catch (error) {
      if (!identical(error, AppError.needsPassword) || !mounted) rethrow;
      await askPassphrase(
        context,
        title: 'Unlock the backup',
        message: file.isBundle
            ? 'Enter the password you chose for this backup.'
            : 'Enter the passphrase this vault had when it was backed up.',
        label: file.isBundle ? 'Backup password' : 'Passphrase',
        action: 'Unlock',
        onSubmit: (password) async => keep(
          await app.restores.openBackup(file.text, password: password),
        ),
        // A single vault in use here opens with this device's key for it.
        biometricVault: file.isBundle ? null : file.id,
        onBiometric: () async =>
            keep(await app.restores.openBackup(file.text, biometric: true)),
      );
    } finally {
      waiting = false;
    }
    final backup = opened;
    if (backup == null) return;
    if (!mounted) return backup.dispose();
    try {
      for (final entry in backup.entries) {
        await app.restores.unlockEntry(entry);
      }
    } catch (_) {
      backup.dispose();
      rethrow;
    }
    if (!mounted) return backup.dispose();
    // The keys it holds lock with the app, open vault or not.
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
      subtitle: backup == null ? null : 'Choose what to bring back',
      child: backup == null
          ? EmptyState(
              icon: AppIcon.restoreBackup,
              title: 'Choose a backup file',
              message:
                  'Pick a .anon file saved from Bitanon. You choose which '
                  'vaults and accounts to restore before anything changes.',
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
                          onOpened: () => setState(() {}),
                        ),
                      RestoreSummary(
                        backup: backup,
                        modes: _modes,
                        picks: _picks,
                        onOpened: () => setState(() {}),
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
