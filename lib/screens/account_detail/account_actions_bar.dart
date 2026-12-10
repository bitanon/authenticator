import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../models/account.dart';
import '../../shared/actions.dart';
import '../../shared/overlays.dart';
import '../../shared/prompts/passphrase_prompt.dart';
import '../../shared/theme/tokens.dart';
import 'move_account_sheet.dart';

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
            shell.open(AppPage.export([account]));
          }
        }),
        button(AppActions.move, () => moveOrCopyAccount(context, account)),
      ],
    );
  }
}
