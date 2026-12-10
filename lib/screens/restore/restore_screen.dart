import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../logic/state/restore_session.dart';
import '../../shared/app_icons.dart';
import '../../shared/forms.dart';
import '../../shared/layout.dart';
import '../../shared/prompts/passphrase_prompt.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/pages.dart';
import 'restore_summary.dart';
import 'restore_vault_tile.dart';

/// Restores from a backup file on one page: choose the file, open it,
/// choose what to do with each vault and which accounts to bring, then
/// restore.
class RestoreScreen extends StatefulWidget {
  const RestoreScreen({super.key});

  @override
  State<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends State<RestoreScreen> {
  RestoreSession? _session;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session ??= RestoreSession(AppScope.appOf(context))..addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _session?.dispose();
    super.dispose();
  }

  /// Opens a backup with the app's key when it was saved under the current
  /// passphrase, and otherwise asks for the passphrase it was saved under.
  Future<void> _choose() async {
    final app = AppScope.appOf(context);
    await _session!.open(
      (onSubmit) => askPassphrase(
        context,
        title: 'Open the backup',
        message: app.hasPassphrase
            ? 'Enter the passphrase Bitanon had when this backup was saved.'
            : 'Enter the passphrase Bitanon had when this backup was saved. '
                  'It becomes your passphrase on this device.',
        action: 'Open',
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session!;
    final backup = session.backup;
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
                        RestoreVaultTile(session: session, entry: entry),
                      RestoreSummary(session: session),
                      const SizedBox(height: Space.xl),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
