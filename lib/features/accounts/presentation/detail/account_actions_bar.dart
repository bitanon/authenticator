import 'package:material_ui/material_ui.dart';

import '../../../../app/app_actions.dart';
import '../../../../app/app_scope.dart';
import '../../../../shared/actions.dart';
import '../../../../shared/overlays.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../vault/model/account.dart';
import '../../../unlock/presentation/credential_prompt.dart';
import '../../../vault/presentation/vault_prompts.dart';
import '../export_screen.dart';

/// Pin, Export, and Move or copy for one account.
class AccountActionsBar extends StatelessWidget {
  const AccountActionsBar({super.key, required this.account});

  final Account account;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    Widget button(AppAction action, VoidCallback onPressed) =>
        OutlinedButton.icon(
          icon: Icon(action.icon.data),
          label: Text(action.label),
          onPressed: onPressed,
        );
    return Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        button(
          account.pinned ? AppActions.unpin : AppActions.pin,
          () => runAction(
            context,
            () => app.accountActions.setPinned(
              shownVaultId(context),
              account.id,
              !account.pinned,
            ),
          ),
        ),
        button(AppActions.export, () async {
          if (await confirmAccess(context, action: AppActions.export.label)) {
            shell.open(exportPage([account]));
          }
        }),
        button(AppActions.move, () => moveOrCopyAccount(context, account)),
      ],
    );
  }
}
