import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/brand_tile.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../../../shared/widgets/gradient_scaffold.dart';
import 'account_details_table.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../../shared/widgets/copy_text.dart';
import '../../domain/account.dart';
import '../../domain/totp.dart';
import 'account_actions.dart';
import 'account_qr_sheet.dart';
import 'detail_code_card.dart';

class DetailScreen extends StatefulWidget {
  final String accountId;

  const DetailScreen({super.key, required this.accountId});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  bool _flash = false;

  Future<void> _copy(Account acct, AppTheme theme) async {
    final copied = await copyText(
      context,
      theme,
      Totp.codeFor(acct),
      '${acct.issuer} code copied',
      sensitive: false,
    );
    if (!mounted || !copied) return;
    setState(() => _flash = true);
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _flash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppScope.themeOf(context);
    final app = AppScope.appOf(context);

    return GradientScaffold(
      theme: theme,
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final matches = app.accounts.where((a) => a.id == widget.accountId);
          final acct = matches.isEmpty ? null : matches.first;
          if (acct == null) {
            // Account was deleted while this screen is animating away.
            return const SizedBox.shrink();
          }
          return Column(
            children: [
              ScreenHeader(
                theme: theme,
                title: 'Account',
                onBack: () => Navigator.pop(context),
                action: IconSquareButton(
                  theme: theme,
                  icon: 'qr',
                  onTap: () => showAccountQrSheet(
                    context: context,
                    theme: theme,
                    account: acct,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
                  children: [
                    _identity(theme, acct),
                    const SizedBox(height: 24),
                    DetailCodeCard(
                      theme: theme,
                      account: acct,
                      flash: _flash,
                      onTap: () => _copy(acct, theme),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      theme: theme,
                      icon: _flash ? 'check' : 'copy',
                      label: _flash ? 'Copied to clipboard' : 'Copy code',
                      onPressed: () => _copy(acct, theme),
                    ),
                    const SizedBox(height: 22),
                    AccountDetailsTable(
                      key: ValueKey(acct.id),
                      theme: theme,
                      account: acct,
                    ),
                    const SizedBox(height: 14),
                    AccountActions(acct: acct),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _identity(AppTheme theme, Account acct) {
    return Column(
      children: [
        const SizedBox(height: 6),
        BrandTile(account: acct, size: 64, radius: 20),
        const SizedBox(height: 14),
        Text(acct.issuer, style: theme.ui(size: 21, weight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(
          acct.label,
          style: theme.ui(
            size: 13.5,
            weight: FontWeight.w400,
            color: theme.muted,
          ),
        ),
      ],
    );
  }
}
