import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../unlock/presentation/new_passphrase_fields.dart';
import '../application/backup.dart';
import '../data/backup_file.dart';

/// Saves every vault in one file under a password the user chooses.
Future<void> backUpAllVaults(BuildContext context) async {
  final app = AppScope.appOf(context);
  final count = app.vaults.length;
  BackupText? backup;
  final chosen = await askNewPassword(
    context,
    title: 'Back up all vaults',
    message:
        'Saves ${countLabel(count, 'vault')} in one encrypted file. To '
        'restore it, you need this password and the passphrase of each '
        'vault. Keep the password somewhere safe.',
    action: 'Continue',
    onSubmit: (password) async =>
        backup = await app.backups.exportAll(password),
  );
  final made = backup;
  if (!chosen || made == null || !context.mounted) return;
  await _save(context, made, BackupFile.bundleFileName(app.now()));
}

/// Saves the open vault in a file that opens with its passphrase.
Future<void> backUpOpenVault(BuildContext context) async {
  final app = AppScope.appOf(context);
  final name = app.session.record?.name;
  if (name == null) return;
  BackupText? backup;
  await runAction(
    context,
    () async => backup = await app.backups.exportOpenVault(),
  );
  final made = backup;
  if (made == null || !context.mounted) return;
  await _save(context, made, BackupFile.vaultFileName(name));
}

/// Asks where to save [backup], then records the backup time. The backup
/// was opened again before this, so the message says it was checked.
Future<void> _save(
  BuildContext context,
  BackupText backup,
  String fileName,
) async {
  final app = AppScope.appOf(context);
  var saved = false;
  await runAction(context, () async {
    saved = await app.session.autoLock.whileAway(
      () => BackupFile.save(backup.text, fileName: fileName),
    );
    if (saved) await app.backups.markBackedUp(backup.vaultIds);
  });
  if (saved && context.mounted) showSnack(context, 'Backup checked and saved');
}
