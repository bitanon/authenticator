import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../logic/state/restore_session.dart';
import '../../shared/app_icons.dart';
import '../../shared/forms.dart';
import '../../shared/overlays.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/basics.dart';
import '../../utils/format.dart';
import '../../vault/rules/restore_rules.dart';

/// What the restore will do, and the button that does it.
class RestoreSummary extends StatelessWidget {
  const RestoreSummary({super.key, required this.session});

  final RestoreSession session;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final entries = session.backup?.entries ?? const <RestoreEntry>[];
    final lines = [for (final entry in entries) ?_line(entry)];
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
            onPressed: session.hasWork ? () => _restore(context) : null,
          ),
        ],
      ),
    );
  }

  String? _line(RestoreEntry entry) {
    final choice = session.choiceOf(entry);
    // A merge leaves out what this device deleted, so it gives the count.
    final count = choice.accountIds == null && choice.mode != RestoreMode.merge
        ? 'every account'
        : countLabel(session.picksOf(entry).length, 'account');
    return switch (choice.mode) {
      RestoreMode.add => 'Add ${entry.name} with $count',
      RestoreMode.merge => 'Merge $count into ${entry.local?.name}',
      RestoreMode.copy => 'Add a copy of ${entry.name} with $count',
      RestoreMode.skip => null,
    };
  }

  Future<void> _restore(BuildContext context) async {
    final shell = AppScope.shellOf(context);
    final root = Navigator.of(context, rootNavigator: true).context;
    final result = await session.restore();
    shell.close<RestorePage>();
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
