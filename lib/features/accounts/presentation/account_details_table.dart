import 'package:material_ui/material_ui.dart';

import '../../../shared/copy_text.dart';
import '../../../shared/theme.dart';
import '../domain/account.dart';

/// The account's TOTP settings, with the secret key hidden until [authorize]
/// allows it.
class AccountDetailsTable extends StatefulWidget {
  final Account account;
  final Future<bool> Function()? authorize;

  const AccountDetailsTable({super.key, required this.account, this.authorize});

  @override
  State<AccountDetailsTable> createState() => _AccountDetailsTableState();
}

class _AccountDetailsTableState extends State<AccountDetailsTable> {
  bool _revealed = false;

  Future<void> _copySecret() async {
    if (await widget.authorize?.call() == false || !mounted) return;
    await copyText(
      context,
      widget.account.secret,
      'Secret key copied',
      sensitive: true,
    );
  }

  Future<void> _toggleSecret() async {
    if (!_revealed && await widget.authorize?.call() == false) return;
    if (mounted) setState(() => _revealed = !_revealed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final account = widget.account;
    final valueStyle = theme.ui(size: 14.5);
    final link = TextButton.styleFrom(
      padding: EdgeInsets.zero,
      alignment: AlignmentDirectional.centerStart,
    );
    TableRow row(String label, Widget value) => TableRow(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 10, 14),
          child: Text(label, style: theme.ui(size: 14, color: theme.muted)),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(0, 14, 16, 14),
          child: value,
        ),
      ],
    );

    return Container(
      decoration: theme.cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Table(
        columnWidths: const {0: FractionColumnWidth(0.38)},
        border: TableBorder(horizontalInside: BorderSide(color: theme.border)),
        children: [
          row(
            'Secret key',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _revealed ? account.secret : '•••• •••• •••• ••••',
                  style: theme.mono(size: 13.5, weight: FontWeight.w500),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      style: link,
                      onPressed: _toggleSecret,
                      child: Text(_revealed ? 'Hide' : 'Reveal'),
                    ),
                    if (_revealed)
                      TextButton(
                        style: link,
                        onPressed: _copySecret,
                        child: const Text('Copy'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          row('Type', Text('Time-based (TOTP)', style: valueStyle)),
          row('Algorithm', Text(account.algorithm, style: valueStyle)),
          row('Digits', Text('${account.digits}', style: valueStyle)),
          row('Period', Text('${account.period}s', style: valueStyle)),
        ],
      ),
    );
  }
}
