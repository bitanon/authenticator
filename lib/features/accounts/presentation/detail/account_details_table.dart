import 'package:material_ui/material_ui.dart';

import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/copy_text.dart';
import '../../domain/account.dart';

class AccountDetailsTable extends StatefulWidget {
  final Account account;
  final AppTheme theme;

  const AccountDetailsTable({
    super.key,
    required this.account,
    required this.theme,
  });

  @override
  State<AccountDetailsTable> createState() => _AccountDetailsTableState();
}

class _AccountDetailsTableState extends State<AccountDetailsTable> {
  bool _revealed = false;

  Future<bool> _copySecret() => copyText(
    context,
    widget.theme,
    widget.account.secret,
    'Secret key copied',
    sensitive: true,
  );

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final account = widget.account;
    final valueStyle = theme.ui(size: 14.5, weight: FontWeight.w500);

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
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: BorderRadius.circular(theme.radius),
        border: Border.all(color: theme.border),
      ),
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
                TextButtonTheme(
                  data: TextButtonThemeData(
                    style: TextButton.styleFrom(
                      foregroundColor: theme.accent,
                      padding: EdgeInsets.zero,
                      alignment: AlignmentDirectional.centerStart,
                    ),
                  ),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => setState(() => _revealed = !_revealed),
                        child: Text(_revealed ? 'Hide' : 'Reveal'),
                      ),
                      if (_revealed)
                        TextButton(
                          onPressed: _copySecret,
                          child: const Text('Copy'),
                        ),
                    ],
                  ),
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
