import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../../../shared/widgets/toast.dart';
import '../../domain/account.dart';
import 'edit_account_sheet.dart';

class AccountActions extends StatelessWidget {
  final Account acct;
  const AccountActions({super.key, required this.acct});
  @override
  Widget build(BuildContext context) {
    final theme = AppScope.themeOf(context);
    final app = AppScope.appOf(context);
    return Row(
      children: [
        Expanded(
          child: GhostButton(
            theme: theme,
            icon: 'edit',
            label: 'Edit',
            onPressed: () => showEditAccountSheet(
              context: context,
              theme: theme,
              account: acct,
              onSave: (issuer, label) async {
                try {
                  await app.saveEdit(acct.id, issuer: issuer, label: label);
                } catch (_) {
                  if (context.mounted) {
                    showAppToast(context, theme, 'Could not save changes');
                  }
                  return;
                }
                if (context.mounted) {
                  showAppToast(context, theme, 'Account updated');
                }
              },
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: GhostButton(
            theme: theme,
            icon: 'trash',
            label: 'Delete',
            color: AppTheme.danger,
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('Delete ${acct.issuer}?'),
                  content: const Text(
                    'Keep a backup if you need this code again.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (confirmed != true || !context.mounted) return;
              try {
                await app.deleteAccount(acct);
              } catch (_) {
                if (context.mounted) {
                  showAppToast(context, theme, 'Could not delete account');
                }
                return;
              }
              if (!context.mounted) return;
              Navigator.pop(context);
              showAppToast(context, theme, '${acct.issuer} removed');
            },
          ),
        ),
      ],
    );
  }
}
