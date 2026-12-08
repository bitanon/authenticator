import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/toast.dart';
import '../application/restore_backup.dart';
import '../data/backup_file.dart';
import 'export_vault_sheet.dart';
import 'import_confirmation.dart';
import 'pin_prompt.dart';

void showBackupActions(BuildContext context) {
  final theme = AppScope.themeOf(context);
  showExportSheet(
    context: context,
    theme: theme,
    count: AppScope.appOf(context).count,
    onExport: () => _exportToFile(context, theme),
    onImport: () => _openBackup(context, theme),
  );
}

Future<void> _exportToFile(BuildContext context, AppTheme theme) async {
  final app = AppScope.appOf(context);
  final blob = app.exportEncrypted();
  if (blob == null) return;
  try {
    final ok = await BackupFile.exportBlob(blob);
    if (context.mounted && ok) {
      showAppToast(context, theme, 'Backup sent to the file picker');
    }
  } catch (_) {
    if (context.mounted) showAppToast(context, theme, 'Export failed');
  }
}

Future<void> _openBackup(BuildContext context, AppTheme theme) async {
  final app = AppScope.appOf(context);
  String message;
  try {
    final count = await restoreBackup(
      app,
      BackupFile.importBlob,
      () async => context.mounted ? askBackupPin(context, theme) : null,
      (total, newKeys) async =>
          context.mounted &&
          await confirmImport(context, theme, total, newKeys),
    );
    if (count == null) return;
    final accounts = "$count ${count == 1 ? 'account' : 'accounts'}";
    if (context.mounted && app.isUnlocked) {
      showAppToast(context, theme, 'Imported $accounts');
    }
    return;
  } on FormatException {
    message = 'Wrong PIN or corrupt file';
  } catch (_) {
    message = 'Could not restore the backup';
  }
  if (!context.mounted || !app.isUnlocked) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      backgroundColor: theme.surface,
      title: const Text('Import failed'),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
