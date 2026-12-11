import 'package:material_ui/material_ui.dart';

import '../../logic/import/account_file.dart';
import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../models/app_error.dart';
import '../../services/picked_file.dart';
import '../app_icons.dart';
import '../overlays.dart';
import 'passphrase_prompt.dart';

/// Lets the user choose an export from another app, asks for its password
/// when it is encrypted, and opens the review list.
Future<void> importAccountFile(BuildContext context) async {
  final shell = AppScope.shellOf(context);
  final session = AppScope.appOf(context).session;
  final autoLock = session.autoLock;
  final epoch = session.epoch;
  String? text;
  await runAction(
    context,
    () async => text = await autoLock.whileAway(
      () => pickTextFile(
        title: 'Choose an export file',
        maxLength: maxAccountFileLength,
      ),
    ),
  );
  final chosen = text;
  if (chosen == null || !context.mounted) return;
  AccountFile? file;
  await runAction(context, () async {
    try {
      file = await parseAccountFile(chosen);
    } on AppError catch (error) {
      if (!identical(error, AppError.needsPassword) || !context.mounted) {
        rethrow;
      }
      await askPassphrase(
        context,
        title: 'Open the encrypted file',
        message: 'Enter the password you chose when you exported it.',
        label: 'File password',
        action: 'Open',
        icon: AppIcon.unlocked,
        onSubmit: (password) async =>
            file = await parseAccountFile(chosen, password: password),
      );
    }
  });
  final opened = file;
  // A lock meanwhile ends the import: its accounts must not show over it.
  if (opened == null || session.epoch != epoch) return;
  shell.open(
    AppPage.review(
      opened.accounts,
      source: 'From a file',
      skipped: opened.skipped,
      plainFile: !opened.encrypted,
    ),
  );
}
