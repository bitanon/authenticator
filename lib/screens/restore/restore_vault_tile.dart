import 'package:material_ui/material_ui.dart';

import '../../logic/state/restore_session.dart';
import '../../models/account.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/basics.dart';
import '../../utils/format.dart';
import '../../vault/rules/restore_rules.dart';

const _modeNames = {
  RestoreMode.add: 'Add',
  RestoreMode.merge: 'Merge',
  RestoreMode.copy: 'Add as copy',
  RestoreMode.skip: 'Skip',
};

/// One vault from the backup: what to do with it and which of its
/// accounts to bring.
class RestoreVaultTile extends StatelessWidget {
  const RestoreVaultTile({
    super.key,
    required this.session,
    required this.entry,
  });

  final RestoreSession session;
  final RestoreEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final choice = session.choiceOf(entry);
    final mode = choice.mode;
    final local = entry.local;
    final record = entry.source.record;
    final status = [
      switch (local) {
        null => 'Not on this device',
        _ when local.isArchived => 'In Archived vaults here',
        _ => 'Also on this device as ${local.name}',
      },
      if (record.isArchived) 'Archived in the backup',
    ].join('. ');
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Row(
            spacing: Space.md,
            children: [
              MonogramTile(
                text: entry.name,
                color: vaultColor(entry.id, record.color),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.name, style: theme.title),
                    Text(status, style: theme.secondary),
                  ],
                ),
              ),
            ],
          ),
          ChoiceField<RestoreMode>(
            label: 'What to do',
            value: mode,
            options: {for (final m in entry.modes) m: _modeNames[m]!},
            onChanged: (mode) => session.chooseMode(entry, mode),
          ),
          if (mode != RestoreMode.skip)
            _AccountList(session: session, entry: entry),
        ],
      ),
    );
  }
}

class _AccountList extends StatelessWidget {
  const _AccountList({required this.session, required this.entry});

  final RestoreSession session;
  final RestoreEntry entry;

  @override
  Widget build(BuildContext context) {
    final status = session.mergeStatusOf(entry);
    bool isDeleted(Account a) => !session.canPick(entry, a.id);
    final chosen = session.picksOf(entry);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${countLabel(chosen.length, 'account')} of ${entry.accounts.length}',
          style: context.theme.caption,
        ),
        for (final account in entry.accounts)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: chosen.contains(account.id),
            onChanged: isDeleted(account)
                ? null
                : (on) => session.pick(
                    entry,
                    on == true
                        ? {...chosen, account.id}
                        : ({...chosen}..remove(account.id)),
                  ),
            title: Text(account.name),
            subtitle: Text(
              status?.archived.contains(account.id) ?? false
                  ? 'Archived here. Restore it from Archived accounts to get '
                        'it back.'
                  : isDeleted(account)
                  ? 'Removed from this vault, so a merge leaves it out. Add '
                        'it again by hand, or choose Add as copy.'
                  : status?.held.contains(account.id) ?? false
                  ? 'Already here'
                  : account.label,
            ),
          ),
      ],
    );
  }
}
