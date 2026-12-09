import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/copy_text.dart';
import '../../../shared/theme.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets.dart';
import '../../accounts/domain/account.dart';
import '../../accounts/domain/totp.dart';
import '../../accounts/presentation/account_widgets.dart';
import '../../accounts/presentation/add_account_sheet.dart';
import '../../accounts/presentation/detail_screen.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../settings/presentation/settings_screen.dart';
import 'vaults_screen.dart';

/// Replaces the whole stack with the vault chooser and opens [VaultScreen]
/// above it, so pressing Back always returns to the chooser.
///
/// Used after onboarding, where the setup flow is the root and must be
/// replaced rather than left underneath.
void openVaultAboveChooser(BuildContext context) {
  final nav = Navigator.of(context);
  nav.pushAndRemoveUntil(appRoute(const VaultsScreen()), (_) => false);
  nav.push(appRoute(const VaultScreen()));
}

/// The open vault: its searchable, sortable account list.
class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _search = TextEditingController();
  bool _sortAz = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final app = AppScope.appOf(context);
    return GradientScaffold(
      maxWidth: 760,
      child: ListenableBuilder(
        listenable: Listenable.merge([app, _search]),
        builder: (context, _) {
          if (!app.isUnlocked) {
            // A vault route left on screen while locked.
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  Icon(Icons.lock_outline, size: 34, color: theme.dim),
                  Text(
                    'Vault is locked',
                    style: theme.ui(
                      size: 15,
                      weight: FontWeight.w600,
                      color: theme.muted,
                    ),
                  ),
                ],
              ),
            );
          }
          final accounts = filterAccounts(
            app.accounts,
            _search.text,
            ascending: _sortAz,
          );
          return Stack(
            children: [
              Column(
                children: [
                  _header(theme, app.activeVault?.name ?? 'Vault'),
                  Expanded(
                    child: accounts.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 100),
                            children: [_empty(theme)],
                          )
                        : _list(theme, accounts, app.security.hideCodes),
                  ),
                ],
              ),
              Positioned(
                right: 20,
                bottom: 20,
                child: FloatingActionButton.extended(
                  heroTag: null,
                  backgroundColor: theme.accent,
                  foregroundColor: theme.onAccent,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add account'),
                  onPressed: () => openAddAccountSheet(context),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _header(AppTheme theme, String vaultName) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 1,
                children: [
                  Text(
                    'BITANON',
                    style: theme.ui(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: theme.dim,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Tooltip(
                    message: 'Switch vault',
                    child: TextButton(
                      // The chooser is always the screen beneath the vault.
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        foregroundColor: theme.text,
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          Flexible(
                            child: Text(
                              vaultName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.ui(
                                size: 30,
                                weight: FontWeight.w700,
                                height: 1.05,
                              ),
                            ),
                          ),
                          Icon(Icons.unfold_more, color: theme.muted),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            IconSquareButton(
              tooltip: 'Back up or restore vault',
              icon: Icons.backup_outlined,
              onTap: () => showBackupActions(context, vaultScope: true),
            ),
            const SizedBox(width: 9),
            IconSquareButton(
              icon: Icons.settings_outlined,
              tooltip: 'Vault settings',
              onTap: () => Navigator.push(
                context,
                appRoute(const VaultSettingsScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          style: theme.ui(size: 16),
          decoration: InputDecoration(
            hintText: 'Search accounts',
            prefixIcon: Icon(Icons.search_rounded, color: theme.muted),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: _search.clear,
                  ),
          ),
        ),
      ],
    ),
  );

  Widget _empty(AppTheme theme) {
    final searching = _search.text.trim().isNotEmpty;
    return Container(
      decoration: theme.cardDecoration(),
      padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
      child: Column(
        children: [
          IconWell(
            icon: searching ? Icons.search_off_rounded : Icons.key_rounded,
          ),
          const SizedBox(height: 16),
          Text(
            searching ? 'No matching accounts' : 'No accounts yet',
            textAlign: TextAlign.center,
            style: theme.ui(size: 20, weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            searching
                ? 'Try a different account name or email address.'
                : 'Scan a setup QR code or enter a setup key to get started.',
            textAlign: TextAlign.center,
            style: theme.ui(
              size: 13,
              weight: FontWeight.w400,
              color: theme.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(AppTheme theme, List<Account> accounts, bool hideCodes) =>
      CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 8, 18, 4),
            sliver: SliverToBoxAdapter(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      countLabel(accounts.length, 'account'),
                      style: theme.ui(size: 14, color: theme.muted),
                    ),
                  ),
                  Tooltip(
                    message: _sortAz ? 'Sort Z to A' : 'Sort A to Z',
                    child: TextButton.icon(
                      onPressed: () => setState(() => _sortAz = !_sortAz),
                      style: TextButton.styleFrom(foregroundColor: theme.muted),
                      icon: const Icon(Icons.swap_vert_rounded, size: 18),
                      label: Text(_sortAz ? 'A–Z' : 'Z–A'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 100),
            sliver: SliverList.builder(
              itemCount: accounts.length,
              itemBuilder: (context, index) => Padding(
                key: ValueKey(accounts[index].id),
                padding: const EdgeInsets.only(bottom: 10),
                child: _AccountCard(
                  account: accounts[index],
                  hideCodes: hideCodes,
                ),
              ),
            ),
          ),
        ],
      );
}

/// A vault list row: brand tile, issuer + live code + label, copy button,
/// and a countdown indicator whose style follows the theme.
class _AccountCard extends StatefulWidget {
  final Account account;
  final bool hideCodes;

  const _AccountCard({required this.account, required this.hideCodes});

  @override
  State<_AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<_AccountCard> {
  bool _flash = false;

  Future<void> _copy() async {
    final acct = widget.account;
    final copied = await copyText(
      context,
      Totp.codeFor(acct),
      '${acct.issuer} code copied',
      sensitive: false,
    );
    if (!mounted || !copied) return;
    setState(() => _flash = true);
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _flash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final acct = widget.account;
    final hidden = widget.hideCodes;
    final style = theme.countdown;

    return Material(
      color: _flash
          ? Color.alphaBlend(theme.accentSoft, theme.surface)
          : theme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        side: BorderSide(
          color: _flash ? theme.accent.withValues(alpha: 0.6) : theme.borderHi,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          appRoute(DetailScreen(accountId: acct.id)),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  style == CountdownStyle.logo
                      ? AccountTile(account: acct)
                      : BrandTile(account: acct, radius: theme.tileRadius),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          acct.issuer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.ui(size: 15, weight: FontWeight.w700),
                        ),
                        if (acct.label.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            acct.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.secondary,
                          ),
                        ],
                        const SizedBox(height: 6),
                        ValueListenableBuilder<int>(
                          valueListenable: appTick,
                          builder: (context, _, _) {
                            final expiring =
                                !hidden && Totp.remaining(acct.period) <= 5;
                            return FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                Totp.format(
                                  hidden
                                      ? '•' * acct.digits
                                      : Totp.codeFor(acct),
                                ),
                                semanticsLabel: hidden ? 'Code hidden' : null,
                                style: theme.mono(
                                  size: 29,
                                  letterSpacing: 1.5,
                                  color: expiring
                                      ? AppTheme.danger
                                      : theme.text,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      IconButton(
                        tooltip: 'Copy ${acct.issuer} code',
                        onPressed: _copy,
                        style: IconButton.styleFrom(
                          backgroundColor: _flash
                              ? theme.accent
                              : theme.surface2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        icon: Icon(
                          _flash ? Icons.check_rounded : Icons.copy_rounded,
                          size: 19,
                          color: _flash ? theme.onAccent : theme.muted,
                        ),
                      ),
                      if (style == CountdownStyle.bar)
                        CountdownBar(period: acct.period),
                      if (style == CountdownStyle.ring)
                        CountdownRing(period: acct.period, size: 26),
                    ],
                  ),
                ],
              ),
            ),
            if (style == CountdownStyle.border)
              PerimeterCountdown(
                period: acct.period,
                radius: AppTheme.radius,
              ),
          ],
        ),
      ),
    );
  }
}
