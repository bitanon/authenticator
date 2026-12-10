import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/actions.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';

/// A vault or account waiting in a trash, as its row and its sheet show it.
typedef TrashedItem = ({
  String name,
  Color color,
  DateTime deletedAt,

  /// Labelled details for the sheet, such as when a vault was created.
  List<(String, String)> facts,

  /// What Restore does, in a sentence.
  String restoreNote,
});

/// A card in a trash: the item's tile, its name and when it was deleted.
/// Tapping it calls [onTap], which opens [showTrashedSheet].
class TrashedRow extends StatelessWidget {
  const TrashedRow({super.key, required this.item, required this.onTap});

  final TrashedItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: ListTile(
        leading: MonogramTile(text: item.name, color: item.color),
        title: Text(item.name),
        subtitle: Text(
          'Deleted ${relativeTime(context, item.deletedAt, app.now())}',
        ),
        trailing: Icon(AppIcon.forward.data),
        onTap: onTap,
      ),
    );
  }
}

/// Shows [item] with its details, Restore and Delete forever. Calls
/// [restore] or [deleteForever] once the sheet has closed; Delete forever
/// asks first, with [forgetWarning].
Future<void> showTrashedSheet(
  BuildContext context, {
  required TrashedItem item,
  required String forgetWarning,
  required Future<void> Function() restore,
  required Future<void> Function() deleteForever,
}) async {
  final app = AppScope.appOf(context);
  final choice = await showAdaptive<AppAction>(
    context,
    title: item.name,
    subtitle: 'Deleted ${relativeTime(context, item.deletedAt, app.now())}',
    leading: MonogramTile(text: item.name, color: item.color, size: 48),
    builder: (context) => _TrashedBody(item),
  );
  if (!context.mounted) return;
  if (choice == AppActions.restore) {
    await runAction(context, restore, done: '${item.name} restored');
  } else if (choice == AppActions.deleteForever) {
    final sure = await confirm(
      context,
      title: 'Delete ${item.name} forever?',
      message: "$forgetWarning This can't be undone.",
      action: AppActions.deleteForever.label,
      destructive: true,
    );
    if (sure && context.mounted) await runAction(context, deleteForever);
  }
}

class _TrashedBody extends StatelessWidget {
  const _TrashedBody(this.item);

  final TrashedItem item;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final line = BorderSide(color: theme.border);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        if (item.facts.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: Space.md),
            decoration: BoxDecoration(
              border: Border(top: line, bottom: line),
            ),
            child: Column(
              spacing: Space.sm,
              children: [
                for (final (label, value) in item.facts)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: theme.secondary.copyWith(color: theme.dim),
                        ),
                      ),
                      Text(
                        value,
                        style: theme.secondary.copyWith(
                          color: theme.text,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        Text(item.restoreNote, style: theme.secondary),
        const SizedBox(height: Space.xs),
        FilledButton.icon(
          autofocus: true,
          icon: Icon(AppActions.restore.icon.data),
          label: Text(AppActions.restore.label),
          onPressed: () => Navigator.pop(context, AppActions.restore),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.danger,
            side: BorderSide(color: theme.dangerLine),
          ),
          icon: Icon(AppActions.deleteForever.icon.data),
          label: Text(AppActions.deleteForever.label),
          onPressed: () => Navigator.pop(context, AppActions.deleteForever),
        ),
      ],
    );
  }
}
