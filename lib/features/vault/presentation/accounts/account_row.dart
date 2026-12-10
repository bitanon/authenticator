import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/app_icons.dart';
import '../../../../shared/copy_text.dart';
import '../../../../shared/layout.dart';
import '../../../../shared/overlays.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/util.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../../shared/widgets/countdown_ring.dart';
import '../../../accounts/domain/account.dart';
import '../../../accounts/domain/otp.dart';

/// Copies [account]'s current code and names it in the message.
Future<void> copyCode(BuildContext context, Account account) => copyText(
  context,
  Otp.current(account),
  '${account.name} copied',
);

/// A code read aloud one digit at a time.
String spokenCode(String code) => code.split('').join(' ');

/// One account: its brand in the countdown ring, its names and its code.
/// A tap copies the code, and where the details show in a pane beside the
/// list, opens them there too. A long press, right-click or the chevron
/// opens the details.
class AccountRow extends StatelessWidget {
  const AccountRow({super.key, required this.account, this.selected = false});

  final Account account;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final shell = AppScope.shellOf(context);
    final besidePane = context.windowSize != WindowSize.compact;
    void details() => shell.selectAccount(account.id);
    void copy() {
      unawaited(copyCode(context, account));
      if (besidePane) details();
    }

    return Material(
      color: selected ? theme.selected : theme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: selected ? theme.selectedLine : theme.borderHi),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // The face below is the button for screen readers.
        excludeFromSemantics: true,
        onTap: copy,
        onLongPress: details,
        onSecondaryTap: details,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.md,
            Space.md,
            Space.xs,
            Space.md,
          ),
          child: ValueListenableBuilder(
            valueListenable: appTick,
            builder: (context, _, _) => Row(
              spacing: Space.md,
              children: [
                Expanded(
                  child: _Face(
                    account,
                    onCopy: copy,
                    hint: besidePane
                        ? 'copy the code and show its details'
                        : 'copy the code',
                  ),
                ),
                if (account.kind == OtpKind.hotp)
                  IconButton(
                    tooltip: '${AppActions.nextCode.label} for ${account.name}',
                    icon: Icon(
                      AppActions.nextCode.icon.data,
                      color: theme.accentText,
                    ),
                    onPressed: () => runAction(
                      context,
                      () => AppScope.appOf(context).accountActions
                          .advanceCounter(shownVaultId(context), account.id),
                    ),
                  ),
                IconButton(
                  tooltip: 'Details for ${account.name}',
                  icon: Icon(AppIcon.forward.data),
                  onPressed: details,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face(this.account, {required this.onCopy, required this.hint});

  final Account account;
  final VoidCallback onCopy;

  /// What a tap does, for screen readers.
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final timed = account.kind != OtpKind.hotp;
    final code = Otp.current(account);
    final left = timed ? Otp.remaining(account.period) : null;
    final ending = left != null && left <= 5;
    return Semantics(
      button: true,
      onTap: onCopy,
      label: [
        account.name,
        if (account.pinned) 'pinned',
        if (account.issuer.isNotEmpty && account.label.isNotEmpty)
          account.label,
        'code ${spokenCode(code)}',
        if (left != null) '$left seconds left',
      ].join(', '),
      onTapHint: hint,
      excludeSemantics: true,
      child: Row(
        spacing: Space.md,
        children: [
          CountdownRing(
            remaining: timed ? Otp.progress(account.period) : null,
            child: MonogramTile(text: account.name, color: account.color),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
                  spacing: Space.xs,
                  children: [
                    Flexible(
                      child: Text(
                        account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.title,
                      ),
                    ),
                    if (account.pinned)
                      Icon(AppIcon.pin.data, size: 14, color: theme.dim),
                  ],
                ),
                if (account.issuer.isNotEmpty && account.label.isNotEmpty)
                  Text(
                    account.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.secondary,
                  ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Otp.format(code),
                    style: theme.code.copyWith(
                      color: ending ? theme.danger : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
