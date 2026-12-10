import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../overlays.dart';

/// Saves every vault in one encrypted file that opens with the passphrase.
/// The backup is opened again before the save dialog shows, so the message
/// says it was checked.
Future<void> backUpAllVaults(BuildContext context) async {
  final app = AppScope.appOf(context);
  var saved = false;
  await runAction(context, () async => saved = await app.backups.saveBackup());
  if (saved && context.mounted) showSnack(context, 'Backup checked and saved');
}
