import 'package:material_ui/material_ui.dart';

import '../actions.dart';
import '../app_icons.dart';
import '../overlays.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/basics.dart';

/// An archived vault or an archived account, as its row and its sheet
/// show it.
typedef RestorableItem = ({
  String name,
  Color color,

  /// Where it is and since when, such as "Archived 2 days ago".
  String status,

  /// Labelled details for the sheet, such as when a vault was created.
  List<(String, String)> facts,

  /// What Restore does, in a sentence.
  String restoreNote,
});

/// A card for [item]: its tile, its name and its status. Tapping it calls
/// [onTap], which opens [showRestorableSheet].
class RestorableRow extends StatelessWidget {
  const RestorableRow({super.key, required this.item, required this.onTap});

  final RestorableItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: ListTile(
        leading: MonogramTile(text: item.name, color: item.color),
        title: Text(item.name),
        subtitle: Text(item.status),
        trailing: Icon(AppIcon.forward.data),
        onTap: onTap,
      ),
    );
  }
}

/// Shows [item] with its details, Restore and Delete forever. Calls
/// [restore], which returns the name the item came back under, or
/// [deleteForever] once the sheet has closed; Delete forever
/// asks a final time first, with [forgetWarning].
Future<void> showRestorableSheet(
  BuildContext context, {
  required RestorableItem item,
  required String forgetWarning,
  required Future<String> Function() restore,
  required Future<void> Function() deleteForever,
}) async {
  final choice = await showAdaptive<AppAction>(
    context,
    title: item.name,
    subtitle: item.status,
    leading: MonogramTile(text: item.name, color: item.color, size: 48),
    builder: (context) => _Body(item),
  );
  if (!context.mounted) return;
  if (choice == AppActions.restore) {
    var name = item.name;
    final restored = await runAction(
      context,
      () async => name = await restore(),
    );
    if (restored && context.mounted) showSnack(context, '$name restored');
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

class _Body extends StatelessWidget {
  const _Body(this.item);

  final RestorableItem item;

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
