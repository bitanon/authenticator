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
