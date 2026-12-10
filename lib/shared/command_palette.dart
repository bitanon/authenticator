import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_icons.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';
import 'util.dart';

/// One entry in the command palette.
@immutable
class Command {
  const Command(this.label, this.icon, this.run, {this.hint});

  final String label;
  final AppIcon icon;
  final VoidCallback run;

  /// Shown at the end of the row, such as a shortcut.
  final String? hint;
}

/// Opens a filter box over [commands]. Typing narrows them with the same
/// matching as search, arrow keys move, and Enter runs the chosen one.
Future<void> showCommandPalette(
  BuildContext context,
  List<Command> commands,
) async {
  final chosen = await showDialog<Command>(
    context: context,
    builder: (context) => _Palette(commands),
  );
  chosen?.run();
}

class _Palette extends StatefulWidget {
  const _Palette(this.commands);

  final List<Command> commands;

  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  var _query = '';
  var _index = 0;

  List<Command> get _matches {
    final ranked = [
      for (final (i, command) in widget.commands.indexed)
        if (matchRank(_query, command.label) case final rank?)
          (rank: rank, order: i, command: command),
    ]..sort((a, b) => a.rank != b.rank ? a.rank - b.rank : a.order - b.order);
    return [for (final item in ranked) item.command];
  }

  void _move(int by, int count) {
    if (count == 0) return;
    setState(() => _index = (_index + by) % count);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final matches = _matches;
    final index = matches.isEmpty ? 0 : _index.clamp(0, matches.length - 1);
    void run() {
      if (matches.isNotEmpty) Navigator.pop(context, matches[index]);
    }

    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.fromLTRB(
        Space.lg,
        Space.xxl * 2,
        Space.lg,
        Space.lg,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 480),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                _move(1, matches.length),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                _move(-1, matches.length),
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(Space.md),
                child: TextField(
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'Type a command, vault or account',
                    prefixIcon: Icon(AppIcon.search.data),
                  ),
                  onChanged: (value) => setState(() {
                    _query = value;
                    _index = 0;
                  }),
                  onSubmitted: (_) => run(),
                ),
              ),
              Flexible(
                child: matches.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(Space.xl),
                        child: Text('Nothing matches', style: theme.secondary),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(
                          Space.sm,
                          0,
                          Space.sm,
                          Space.sm,
                        ),
                        itemCount: matches.length,
                        itemBuilder: (context, i) => ListTile(
                          selected: i == index,
                          leading: Icon(matches[i].icon.data),
                          title: Text(matches[i].label),
                          trailing: switch (matches[i].hint) {
                            final hint? => Text(hint),
                            null => null,
                          },
                          onTap: () => Navigator.pop(context, matches[i]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
