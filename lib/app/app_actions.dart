import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../shared/actions.dart';
import '../shared/app_icons.dart';

/// The app's actions, each defined once. Browsers keep Ctrl+L for the
/// address bar, so on the web Lock adds Shift.
abstract final class AppActions {
  static const lock = AppAction(
    'Lock now',
    AppIcon.lock,
    key: LogicalKeyboardKey.keyL,
    shift: kIsWeb,
  );
  static const palette = AppAction(
    'Find anything',
    AppIcon.palette,
    key: LogicalKeyboardKey.keyK,
  );
  static const search = AppAction(
    'Search accounts',
    AppIcon.search,
    key: LogicalKeyboardKey.keyF,
  );
  static const settings = AppAction(
    'Settings',
    AppIcon.settings,
    key: LogicalKeyboardKey.comma,
  );
  static const addAccount = AppAction('Add account', AppIcon.add);
  static const copyCode = AppAction('Copy code', AppIcon.copy);
  static const nextCode = AppAction('Next code', AppIcon.nextCode);
  static const pin = AppAction('Pin', AppIcon.pin);
  static const unpin = AppAction('Unpin', AppIcon.pin);
  static const rename = AppAction('Rename', AppIcon.edit);
  static const export = AppAction('Export', AppIcon.export);
  static const move = AppAction('Move or copy', AppIcon.move);
  static const delete = AppAction('Delete', AppIcon.delete);
  static const restore = AppAction('Restore', AppIcon.restore);
  static const deleteForever = AppAction(
    'Delete forever',
    AppIcon.deleteForever,
  );
  static const emptyTrash = AppAction('Empty trash', AppIcon.emptyTrash);
  static const trash = AppAction('Trash', AppIcon.trash);
  static const archiveVault = AppAction('Archive vault', AppIcon.archive);
  static const archivedVaults = AppAction(
    'Archived vaults',
    AppIcon.archived,
  );
  static const backUp = AppAction('Back up', AppIcon.backup);
  static const backUpAll = AppAction('Back up all vaults', AppIcon.backup);
  static const restoreBackup = AppAction(
    'Restore from backup',
    AppIcon.restoreBackup,
  );
  static const newVault = AppAction('New vault', AppIcon.add);
  static const scan = AppAction('Scan a QR code', AppIcon.scan);
  static const manual = AppAction('Enter a setup key', AppIcon.manual);
  static const importFile = AppAction('Import from a file', AppIcon.fileImport);
}
