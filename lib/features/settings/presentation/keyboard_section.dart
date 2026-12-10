import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/format.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import 'settings_screen.dart';

/// Whether this platform usually has a keyboard: desktops and the web.
bool get hasKeyboardShortcuts =>
    kIsWeb ||
    const {
      TargetPlatform.windows,
      TargetPlatform.macOS,
      TargetPlatform.linux,
    }.contains(defaultTargetPlatform);

/// Every shortcut, with its keys. The ones that belong to an action come
/// from it, so this list shows the keys that actually work.
List<(String, List<String>)> get _shortcuts => [
  for (final action in [
    AppActions.palette,
    AppActions.search,
    AppActions.lock,
    AppActions.settings,
  ])
    if (action.keys case final keys?) (action.label, keys.split('+')),
  ('Copy the code that matches the search', ['Enter']),
  ('Move from the search to the accounts', ['Down']),
  ('Clear the search or close a prompt', ['Esc']),
];

/// A row that lists the keyboard shortcuts.
class KeyboardSection extends StatelessWidget {
  const KeyboardSection({super.key});

  @override
  Widget build(BuildContext context) => SettingsCard(
    children: [
      ListTile(
        leading: const SettingIcon(AppIcon.shortcuts),
        title: const Text('Keyboard shortcuts'),
        trailing: SettingTrailing(
          value: countLabel(_shortcuts.length, 'shortcut'),
        ),
        onTap: () => showAdaptive<void>(
          context,
          title: 'Keyboard shortcuts',
          builder: (context) => const _ShortcutList(),
        ),
      ),
    ],
  );
}

class _ShortcutList extends StatelessWidget {
  const _ShortcutList();

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (name, keys) in _shortcuts)
          Semantics(
            label: '$name: ${keys.join(' ')}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: Space.sm),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: theme.border)),
              ),
              child: Row(
                spacing: Space.md,
                children: [
                  Expanded(child: Text(name, style: theme.body)),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: Space.xs,
                    children: [for (final key in keys) _Keycap(key)],
                  ),
                ],
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(top: Space.md),
            child: TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ),
        ),
      ],
    );
  }
}

class _Keycap extends StatelessWidget {
  const _Keycap(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Container(
      constraints: const BoxConstraints(minWidth: Space.xxl - Space.xs),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.sm,
        vertical: Space.xs,
      ),
      decoration: BoxDecoration(
        color: theme.surface2,
        borderRadius: BorderRadius.circular(Radii.sm * 0.5),
        border: Border(
          top: BorderSide(color: theme.borderHi),
          left: BorderSide(color: theme.borderHi),
          right: BorderSide(color: theme.borderHi),
          bottom: BorderSide(color: theme.borderHi, width: 2),
        ),
      ),
      alignment: Alignment.center,
      child: Text(label, style: theme.caption.copyWith(color: theme.text)),
    );
  }
}
