import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_icons.dart';

/// One thing the user can do, with one label, icon and shortcut wherever it
/// appears: header buttons, menus, tooltips and the command palette.
@immutable
class AppAction {
  const AppAction(this.label, this.icon, {this.key, this.shift = false});

  final String label;
  final AppIcon icon;

  /// The key pressed with Ctrl, or Cmd on Apple devices.
  final LogicalKeyboardKey? key;
  final bool shift;

  static bool get _apple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  SingleActivator? get activator => switch (key) {
    final key? => SingleActivator(
      key,
      control: !_apple,
      meta: _apple,
      shift: shift,
    ),
    null => null,
  };

  /// The shortcut as the keyboard shows it, such as "Ctrl+K".
  String? get keys => switch (key) {
    final key? =>
      '${_apple ? 'Cmd' : 'Ctrl'}+${shift ? 'Shift+' : ''}${key.keyLabel}',
    null => null,
  };

  /// The label, with the shortcut when there is one.
  String get tooltip => switch (keys) {
    final keys? => '$label ($keys)',
    null => label,
  };
}

/// A menu entry for [action].
MenuItemButton actionMenuItem(AppAction action, VoidCallback? onPressed) =>
    MenuItemButton(
      leadingIcon: Icon(action.icon.data),
      shortcut: action.activator,
      onPressed: onPressed,
      child: Text(action.label),
    );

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
  static const archive = AppAction('Archive', AppIcon.archive);
  static const restore = AppAction('Restore', AppIcon.restore);
  static const deleteForever = AppAction(
    'Delete forever',
    AppIcon.deleteForever,
  );
  static const deleteAllForever = AppAction(
    'Delete all forever',
    AppIcon.deleteAllForever,
  );
  static const archivedAccounts = AppAction(
    'Archived accounts',
    AppIcon.archived,
  );
  static const archiveVault = AppAction('Archive vault', AppIcon.archive);
  static const archivedVaults = AppAction(
    'Archived vaults',
    AppIcon.archived,
  );
  static const backUpAll = AppAction('Back up all vaults', AppIcon.backup);
  static const restoreBackup = AppAction(
    'Restore from backup',
    AppIcon.restoreBackup,
  );
  static const newVault = AppAction('New vault', AppIcon.add);
  static const scan = AppAction('Scan a QR code', AppIcon.scan);
  static const chooseQrImage = AppAction(
    'Choose a QR code image',
    AppIcon.image,
  );
  static const pasteLink = AppAction('Paste a setup link', AppIcon.paste);
  static const manual = AppAction('Enter a setup key', AppIcon.manual);
  static const importFile = AppAction('Import from a file', AppIcon.fileImport);
}
