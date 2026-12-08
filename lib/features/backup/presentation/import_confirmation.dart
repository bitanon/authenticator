import 'package:material_ui/material_ui.dart';

import '../../../shared/theme/app_theme.dart';

Future<bool> confirmImport(
  BuildContext context,
  AppTheme theme,
  int total,
  int newKeys,
) async {
  final canImport = newKeys > 0;
  Widget metric(String label, int value, {bool highlight = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: theme.ui(color: theme.muted)),
        ),
        Text(
          '$value',
          style: theme.mono(color: highlight ? theme.accent : theme.text),
        ),
      ],
    ),
  );

  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: theme.surface,
          scrollable: true,
          title: Text(canImport ? 'Review import' : 'No new keys'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              metric('Keys in backup', total),
              metric('Duplicates to skip', total - newKeys),
              Divider(color: theme.border),
              metric('New keys to import', newKeys, highlight: true),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(canImport ? 'Cancel' : 'Done'),
            ),
            if (canImport)
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Import $newKeys ${newKeys == 1 ? 'key' : 'keys'}'),
              ),
          ],
        ),
      ) ??
      false;
}
