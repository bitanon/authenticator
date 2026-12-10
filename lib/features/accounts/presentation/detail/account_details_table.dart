import 'package:material_ui/material_ui.dart';

import '../../../../shared/copy_text.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../unlock/presentation/credential_prompt.dart';
import '../../domain/account.dart';

/// The account's settings, with the setup key hidden until access is
/// confirmed.
class AccountDetailsTable extends StatefulWidget {
  const AccountDetailsTable({super.key, required this.account});

  final Account account;

  @override
  State<AccountDetailsTable> createState() => _AccountDetailsTableState();
}

class _AccountDetailsTableState extends State<AccountDetailsTable> {
  var _revealed = false;

  Future<void> _toggle() async {
    if (!_revealed &&
        !await confirmVaultAccess(context, action: 'Show setup key')) {
      return;
    }
    if (mounted) setState(() => _revealed = !_revealed);
  }

  Future<void> _copy() async {
    if (!await confirmVaultAccess(context, action: 'Copy setup key') ||
        !mounted) {
      return;
    }
    await copyText(context, widget.account.secret, 'Setup key copied');
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final account = widget.account;
    final rows = <(String, Widget)>[
      (
        'Setup key',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _revealed ? account.secret : '•' * 16,
              semanticsLabel: _revealed ? null : 'Hidden',
              style: theme.mono(14),
            ),
            Wrap(
              spacing: Space.sm,
              children: [
                TextButton(
                  onPressed: _toggle,
                  child: Text(_revealed ? 'Hide' : 'Show'),
                ),
                if (_revealed)
                  TextButton(onPressed: _copy, child: const Text('Copy')),
              ],
            ),
          ],
        ),
      ),
      ('Type', Text(otpKindLabel(account.kind))),
      ('Algorithm', Text(account.algorithm)),
      ('Digits', Text('${account.digits}')),
      if (account.kind == OtpKind.hotp)
        ('Counter', Text('${account.counter}'))
      else
        ('Period', Text('${account.period} seconds')),
    ];
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, (label, value)) in rows.indexed) ...[
            if (i > 0) const Divider(),
            // One node per row, read as its label and value.
            Semantics(
              container: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.lg,
                  vertical: Space.md,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 112,
                      child: Text(label, style: theme.secondary),
                    ),
                    Expanded(
                      child: DefaultTextStyle.merge(
                        style: theme.label.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                        child: value,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The name of a kind of code, as the details and the Trash show it.
String otpKindLabel(OtpKind kind) => switch (kind) {
  OtpKind.totp => 'Time-based (TOTP)',
  OtpKind.hotp => 'Counter (HOTP)',
  OtpKind.steam => 'Steam Guard',
};
