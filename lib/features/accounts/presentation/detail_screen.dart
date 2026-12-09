import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/copy_text.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../domain/account.dart';
import '../domain/totp.dart';
import 'account_details_table.dart';
import 'account_qr_sheet.dart';
import 'account_widgets.dart';

class DetailScreen extends StatefulWidget {
  final String accountId;

  const DetailScreen({super.key, required this.accountId});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  bool _flash = false;

  Future<void> _copy(Account acct) async {
    final copied = await copyText(
      context,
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
    final app = AppScope.appOf(context);
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final acct = app.accounts
            .where((a) => a.id == widget.accountId)
            .firstOrNull;
        // The account was deleted while this screen is animating away.
        if (acct == null) {
          return const GradientScaffold(child: SizedBox.shrink());
        }
        return BackPage(
          title: 'Account',
          action: IconSquareButton(
            icon: Icons.qr_code_2,
            tooltip: 'Show setup QR code',
            onTap: () async {
              if (await confirmVaultAccess(context) && context.mounted) {
                showAccountQrSheet(context, acct);
              }
            },
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
            children: [
              const SizedBox(height: 6),
              Center(child: BrandTile(account: acct, size: 64, radius: 20)),
              const SizedBox(height: 14),
              AccountCaption(
                account: acct,
                centered: true,
                titleSize: 21,
                titleWeight: FontWeight.w700,
                labelSize: 13.5,
              ),
              const SizedBox(height: 24),
              _codeCard(acct),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: Icon(_flash ? Icons.check_rounded : Icons.copy_rounded),
                label: Text(_flash ? 'Copied to clipboard' : 'Copy code'),
                onPressed: () => _copy(acct),
              ),
              const SizedBox(height: 22),
              AccountDetailsTable(
                key: ValueKey(acct.id),
                account: acct,
                authorize: () => confirmVaultAccess(context),
              ),
              const SizedBox(height: 14),
              Row(
                spacing: 11,
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                      onPressed: () => _edit(acct),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.danger,
                      ),
                      onPressed: () => _delete(acct),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _codeCard(Account account) {
    final theme = context.theme;
    return GestureDetector(
      onTap: () => _copy(account),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
        decoration: theme.cardDecoration(
          fill: _flash ? theme.accentSoft : theme.surface,
          outline: _flash ? theme.accent : theme.border,
        ),
        child: ValueListenableBuilder<int>(
          valueListenable: appTick,
          builder: (context, _, _) {
            final urgent = Totp.remaining(account.period) <= 5;
            final codes = Totp.detailCodes(account);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ONE-TIME CODE',
                      style: theme.ui(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: theme.dim,
                        letterSpacing: 1.2,
                      ),
                    ),
                    CountdownRing(period: account.period, size: 36),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  Totp.format(codes.current),
                  style: theme.mono(
                    size: 48,
                    weight: FontWeight.w700,
                    letterSpacing: 5,
                    height: 1,
                    color: urgent ? AppTheme.danger : theme.text,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  spacing: 7,
                  children: [
                    Icon(Icons.chevron_right, size: 13, color: theme.dim),
                    Text('Next', style: theme.caption),
                    Text(
                      Totp.format(codes.next),
                      style: theme.mono(
                        size: 13,
                        weight: FontWeight.w500,
                        color: theme.muted,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _edit(Account acct) {
    final app = AppScope.appOf(context);
    showAppSheet(
      context: context,
      title: 'Edit account',
      builder: (ctx) => _EditAccountForm(
        account: acct,
        onSave: (issuer, label) {
          Navigator.pop(ctx);
          runAction(
            context,
            () => app.saveEdit(acct.id, issuer: issuer, label: label),
            done: 'Account updated',
            failed: 'Could not save changes',
          );
        },
      ),
    );
  }

  Future<void> _delete(Account acct) async {
    final app = AppScope.appOf(context);
    final confirmed = await confirm(
      context,
      title: 'Delete ${acct.issuer}?',
      message: 'Keep a backup if you need this code again.',
      action: 'Delete',
    );
    if (!confirmed || !mounted) return;
    final deleted = await runAction(
      context,
      () => app.deleteAccount(acct),
      failed: 'Could not delete account',
    );
    if (!deleted || !mounted) return;
    Navigator.pop(context);
    showAppToast(context, '${acct.issuer} removed');
  }
}

class _EditAccountForm extends StatefulWidget {
  final Account account;
  final void Function(String issuer, String label) onSave;

  const _EditAccountForm({required this.account, required this.onSave});

  @override
  State<_EditAccountForm> createState() => _EditAccountFormState();
}

class _EditAccountFormState extends State<_EditAccountForm> {
  late final _issuer = TextEditingController(text: widget.account.issuer);
  late final _label = TextEditingController(text: widget.account.label);

  @override
  void dispose() {
    _issuer.dispose();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final acct = widget.account;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        Row(
          spacing: 13,
          children: [
            BrandTile(account: acct),
            Text(
              '•••• •••• · ${acct.period}s · ${acct.digits} digits',
              style: theme.mono(
                size: 12.5,
                weight: FontWeight.w400,
                color: theme.dim,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        TextField(
          controller: _issuer,
          decoration: InputDecoration(
            labelText: 'Service / Issuer',
            hintText: 'Issuer',
            fillColor: theme.surface2,
          ),
        ),
        TextField(
          controller: _label,
          decoration: InputDecoration(
            labelText: 'Account name',
            hintText: 'you@email.com',
            fillColor: theme.surface2,
          ),
        ),
        ListenableBuilder(
          listenable: _issuer,
          builder: (context, _) => FilledButton.icon(
            icon: const Icon(Icons.check_rounded),
            label: const Text('Save changes'),
            onPressed: _issuer.text.trim().isEmpty
                ? null
                : () => widget.onSave(_issuer.text.trim(), _label.text.trim()),
          ),
        ),
      ],
    );
  }
}
