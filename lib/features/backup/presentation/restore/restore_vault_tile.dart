import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/format.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../accounts/domain/account.dart';
import '../../../accounts/domain/account_merge.dart';
import '../../../unlock/presentation/credential_prompt.dart';
import '../../application/restore_entry.dart';

const _modeNames = {
  RestoreMode.add: 'Add',
  RestoreMode.merge: 'Merge',
  RestoreMode.copy: 'Add as copy',
  RestoreMode.skip: 'Skip',
};

/// One vault from the backup: what to do with it and, once it is
/// unlocked, which of its accounts to bring.
class RestoreVaultTile extends StatelessWidget {
  const RestoreVaultTile({
    super.key,
    required this.entry,
    required this.mode,
    required this.picks,
    required this.onMode,
    required this.onPicks,
    required this.onOpened,
  });

  final RestoreEntry entry;
  final RestoreMode mode;
  final Set<String>? picks;
  final ValueChanged<RestoreMode> onMode;
  final ValueChanged<Set<String>?> onPicks;
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final local = entry.local;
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
                color: vaultColor(entry.id, entry.local?.color),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.name, style: theme.title),
                    Text(
                      switch (local) {
                        null => 'Not on this device',
                        _ when local.isArchived => 'In Archived vaults here',
                        _ => 'Also on this device as ${local.name}',
                      },
                      style: theme.secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          ChoiceField<RestoreMode>(
            label: 'What to do',
            value: mode,
            options: {for (final m in entry.modes) m: _modeNames[m]!},
            onChanged: onMode,
          ),
          if (mode != RestoreMode.skip) ..._accounts(context),
        ],
      ),
    );
  }

  List<Widget> _accounts(BuildContext context) {
    final theme = context.theme;
    if (!entry.isOpen) {
      return [
        Text(
          mode == RestoreMode.add
              ? 'Every account is restored. Unlock it to choose accounts.'
              : 'Unlock it to choose accounts.',
          style: theme.secondary,
        ),
        OutlinedButton.icon(
          icon: Icon(AppIcon.unlocked.data),
          label: const Text('Unlock this vault'),
          onPressed: () async {
            if (await unlockBackupVault(context, entry)) onOpened();
          },
        ),
      ];
    }
    if (mode == RestoreMode.merge && entry.needsLocalPassphrase) {
      return [
        OutlinedButton.icon(
          icon: Icon(AppIcon.unlocked.data),
          label: Text('Unlock ${entry.local!.name} here to merge'),
          onPressed: () async {
            if (await unlockMergeTarget(context, entry)) onOpened();
          },
        ),
      ];
    }
    return [
      _AccountList(entry: entry, mode: mode, picks: picks, onPicks: onPicks),
    ];
  }
}

/// Asks for the passphrase [entry] had when it was backed up, and opens it.
Future<bool> unlockBackupVault(BuildContext context, RestoreEntry entry) {
  final app = AppScope.appOf(context);
  return askPassphrase(
    context,
    title: 'Unlock ${entry.name}',
    message: 'Enter the passphrase it had when it was backed up.',
    action: 'Unlock',
    onSubmit: (p) => app.restores.unlockEntry(entry, passphrase: p),
    biometricVault: entry.id,
    onBiometric: () => app.restores.unlockEntryWithBiometrics(entry),
  );
}

/// Asks for the passphrase of the vault on this device that [entry] merges
/// into, and opens it.
Future<bool> unlockMergeTarget(BuildContext context, RestoreEntry entry) {
  final app = AppScope.appOf(context);
  return askPassphrase(
    context,
    title: 'Unlock ${entry.local!.name}',
    message: 'Enter the passphrase of the vault on this device.',
    action: 'Unlock',
    onSubmit: (p) => app.restores.unlockLocal(entry, p),
    biometricVault: entry.id,
    onBiometric: () => app.restores.unlockLocal(entry, null),
  );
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
    final local = mode == RestoreMode.merge ? entry.localPayload : null;
    final deleted = local?.deleted ?? const <String>{};
    final held = local?.accounts ?? const <Account>[];
    bool isDeleted(Account a) =>
        deleted.contains(accountCredentialFingerprint(a));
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
                  : newAccounts(held, [account]).isEmpty
                  ? 'Already here'
                  : account.label,
            ),
          ),
      ],
    );
  }
}
