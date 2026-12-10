import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/overlays.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/util.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../../shared/widgets/countdown_ring.dart';
import '../../../../vault/model/account.dart';
import '../../../vault/presentation/accounts/account_row.dart';
import '../../domain/otp.dart';

/// The current code, large, with the next one for time-based codes or the
/// counter and Next code for counter-based ones.
class CodePanel extends StatelessWidget {
  const CodePanel({super.key, required this.account});

  final Account account;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final timed = account.kind != OtpKind.hotp;
    return Panel(
      borderColor: theme.borderHi,
      padding: const EdgeInsets.all(Space.xl),
      child: ValueListenableBuilder(
        valueListenable: appTick,
        builder: (context, _, _) {
          final code = Otp.current(account);
          // Red in its last seconds, as in the account list.
          final ending = timed && Otp.remaining(account.period) <= 5;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.md,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Current code',
                      style: theme.label.copyWith(color: theme.muted),
                    ),
                  ),
                  if (timed) _SecondsLeft(account) else _Counter(account),
                ],
              ),
              Semantics(
                label: 'Code ${spokenCode(code)}',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Otp.format(code),
                    style: theme.mono(44, color: ending ? theme.danger : null),
                  ),
                ),
              ),
              if (timed)
                Text(
                  'Next ${Otp.format(Otp.next(account))}',
                  style: theme.mono(15, color: theme.dim),
                ),
              Wrap(
                spacing: Space.sm,
                runSpacing: Space.sm,
                children: [
                  FilledButton.icon(
                    icon: Icon(AppActions.copyCode.icon.data),
                    label: Text(AppActions.copyCode.label),
                    onPressed: () => copyCode(context, account),
                  ),
                  if (!timed)
                    OutlinedButton.icon(
                      icon: Icon(AppActions.nextCode.icon.data),
                      label: Text(AppActions.nextCode.label),
                      onPressed: () => runAction(
                        context,
                        () => AppScope.appOf(context).accountActions
                            .advanceCounter(shownVaultId(context), account.id),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SecondsLeft extends StatelessWidget {
  const _SecondsLeft(this.account);

  final Account account;

  @override
  Widget build(BuildContext context) {
    final left = Otp.remaining(account.period);
    return Semantics(
      label: '$left seconds left',
      excludeSemantics: true,
      child: CountdownRing(
        size: 40,
        stroke: 2.5,
        remaining: Otp.progress(account.period),
        child: Text('$left', style: context.theme.mono(13)),
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter(this.account);

  final Account account;

  @override
  Widget build(BuildContext context) => Text(
    'Counter ${account.counter}',
    style: context.theme.mono(13, color: context.theme.muted),
  );
}
