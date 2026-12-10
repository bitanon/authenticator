import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/overlays.dart';
import '../../../vault/storage/backup_file.dart';

/// Saves every vault in one encrypted file that opens with the passphrase.
/// The backup is opened again before the save dialog shows, so the message
/// says it was checked.
Future<void> backUpAllVaults(BuildContext context) async {
  final app = AppScope.appOf(context);
  var saved = false;
  await runAction(context, () async {
    final backup = await app.backups.export();
    saved = await app.session.autoLock.whileAway(
      () => BackupFile.save(
        backup.text,
        fileName: BackupFile.nameFor(backup.madeAt),
      ),
    );
    if (saved) await app.backups.markBackedUp(backup.madeAt);
  });
  if (saved && context.mounted) showSnack(context, 'Backup checked and saved');
}
