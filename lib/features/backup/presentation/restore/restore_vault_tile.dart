import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../shared/format.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../../vault/actions/restore_entry.dart';
import '../../../../vault/model/account.dart';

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
    required this.entry,
    required this.choice,
    required this.onChoice,
  });

  final RestoreEntry entry;
  final RestoreChoice choice;
  final ValueChanged<RestoreChoice> onChoice;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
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
            onChanged: (mode) =>
                onChoice((mode: mode, accountIds: choice.accountIds)),
          ),
          if (mode != RestoreMode.skip)
            _AccountList(
              entry: entry,
              mode: mode,
              picks: choice.accountIds,
              onPicks: (picks) => onChoice((mode: mode, accountIds: picks)),
            ),
        ],
      ),
    );
  }
}

class _AccountList extends StatelessWidget {
  const _AccountList({
    required this.entry,
    required this.mode,
    required this.picks,
    required this.onPicks,
  });

  final RestoreEntry entry;
  final RestoreMode mode;
  final Set<String>? picks;
  final ValueChanged<Set<String>?> onPicks;

  @override
  Widget build(BuildContext context) {
    final status = mode == RestoreMode.merge
        ? entry.statusIn(AppScope.appOf(context).contentsOf(entry.id))
        : null;
    bool isDeleted(Account a) => status?.deleted.contains(a.id) ?? false;
    final open = [
      for (final account in entry.accounts)
        if (!isDeleted(account)) account.id,
    ];
    final chosen = picks ?? open.toSet();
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
                : (on) => onPicks(
                    on == true
                        ? {...chosen, account.id}
                        : ({...chosen}..remove(account.id)),
                  ),
            title: Text(account.name),
            subtitle: Text(
              isDeleted(account)
                  ? 'Deleted here. Restore it from Trash to get it back.'
                  : status?.held.contains(account.id) ?? false
                  ? 'Already here'
                  : account.label,
            ),
          ),
      ],
    );
  }
}
