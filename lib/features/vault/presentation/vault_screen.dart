import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../app/router.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_icons.dart';
import '../../../shared/widgets/gradient_scaffold.dart';
import '../../../shared/widgets/copy_text.dart';
import '../../accounts/domain/account.dart';
import '../../accounts/presentation/detail/detail_screen.dart';
import '../../backup/presentation/backup_actions.dart';
import '../domain/account_search.dart';
import 'account_card.dart';
import 'add_account_sheet.dart';
import 'vault_empty_state.dart';
import 'vault_header.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  String _q = '';
  bool _sortAz = true;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<bool> _copy(Account a, String code) => copyText(
    context,
    AppScope.themeOf(context),
    code,
    '${a.issuer} code copied',
    sensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    final theme = AppScope.themeOf(context);
    final app = AppScope.appOf(context);

    return GradientScaffold(
      theme: theme,
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final list = filterAccounts(app.accounts, _q, ascending: _sortAz);
          return Stack(
            children: [
              Column(
                children: [
                  VaultHeader(
                    theme: theme,
                    searchCtrl: _searchCtrl,
                    searchFocus: _searchFocus,
                    query: _q,
                    onQueryChanged: (v) => setState(() => _q = v),
                    onBackup: () => showBackupActions(context),
                  ),
                  Expanded(child: _list(theme, list)),
                ],
              ),
              Positioned(
                right: 20,
                bottom: 20,
                child: GestureDetector(
                  onTap: () => openAddAccountSheet(context, theme),
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: theme.accentGradient,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: theme.accent.withValues(alpha: 0.4),
                          blurRadius: 30,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: AppIcon('plus', size: 28, color: theme.onAccent),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _list(AppTheme theme, List<Account> list) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${list.length} ${list.length == 1 ? 'account' : 'accounts'}',
                style: theme.ui(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: theme.dim,
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _sortAz = !_sortAz),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon('sort', size: 15, color: theme.dim),
                    const SizedBox(width: 5),
                    Text(
                      _sortAz ? 'A–Z' : 'Z–A',
                      style: theme.ui(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: theme.dim,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (list.isEmpty)
          VaultEmptyState(theme: theme, query: _q)
        else
          ...list.map(
            (a) => Padding(
              padding: EdgeInsets.only(bottom: theme.isCompact ? 8 : 11),
              child: AccountCard(
                account: a,
                hideCodes: AppScope.appOf(context).security.hideCodes,
                theme: theme,
                onCopy: _copy,
                onOpen: (acct) => Navigator.push(
                  context,
                  appRoute(DetailScreen(accountId: acct.id)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
