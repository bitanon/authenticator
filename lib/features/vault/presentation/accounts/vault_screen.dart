import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/format.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/util.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../accounts/domain/account.dart';
import '../../../accounts/presentation/add_account_sheet.dart';
import 'account_row.dart';
import 'accounts_header.dart';
import 'backup_banner.dart';
import 'empty_vault.dart';

/// The accounts of the vault on screen: the header with search, the backup
/// reminder, the rows and the Add account button.
class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key, this.switcher = true, this.inPane = false});

  /// Whether the vault name opens the vault switcher.
  final bool switcher;

  /// Whether the detail shows beside the list, so the chosen row is marked.
  final bool inPane;

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Enter copies a direct match, or the only one left. Near matches only
  /// show in the list.
  void _copyMatch(List<Account> matches) {
    if (matches.isEmpty) return;
    final first = matches.first;
    final rank = matchRank(_search.text, '${first.issuer} ${first.label}');
    if (matches.length == 1 || (rank != null && rank <= 1)) {
      copyCode(context, first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final accounts = selectedVault(context)?.contents.accounts ?? const [];
    final matches = filterAccounts(accounts, _search.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccountsHeader(
          switcher: widget.switcher,
          search: _search,
          onSearchSubmitted: () => _copyMatch(matches),
        ),
        if (app.data.needsBackup && app.settings.backupReminder)
          const Padding(
            padding: EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, 0),
            child: BackupBanner(),
          ),
        Expanded(
          child: accounts.isEmpty
              ? const EmptyVault()
              : matches.isEmpty
              ? EmptyState(
                  icon: AppIcon.search,
                  title: 'No matches',
                  message: 'No account here matches "${_search.text}".',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Space.lg,
                    Space.md,
                    Space.lg,
                    Space.xxl * 3,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(Space.xs),
                      child: Text(
                        countLabel(matches.length, 'account'),
                        style: context.theme.caption,
                      ),
                    ),
                    for (final account in matches)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.sm),
                        child: AccountRow(
                          key: ValueKey(account.id),
                          account: account,
                          selected:
                              widget.inPane && account.id == shell.accountId,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// The round Add account button for the vault on screen, or null while the
/// vault is empty, since an empty vault shows its own add buttons.
Widget? addAccountButton(BuildContext context) =>
    selectedVault(context)?.contents.accounts.isEmpty ?? true
    ? null
    : const AddAccountButton();

/// The round Add account button.
class AddAccountButton extends StatelessWidget {
  const AddAccountButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Tooltip(
      message: AppActions.addAccount.label,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: theme.accentGradient,
          boxShadow: [
            BoxShadow(
              color: theme.fabGlow,
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openAddAccount(context),
            child: Semantics(
              button: true,
              child: Icon(
                AppActions.addAccount.icon.data,
                size: IconSizes.lg,
                color: theme.onAccent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
