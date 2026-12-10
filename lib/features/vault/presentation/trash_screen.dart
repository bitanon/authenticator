import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/errors.dart';
import '../../../shared/format.dart';
import '../../../shared/layout.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/pages.dart';
import '../data/vault_codec.dart';

const trashPage = ShellPage('trash', _build, ofVault: true);

Widget _build(BuildContext context) => const TrashScreen();

/// The open vault's deleted accounts, kept until they are restored or
/// deleted forever.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final trash = app.trash;
    return BackPage(
      title: 'Trash',
      subtitle: app.session.record?.name,
      actions: [
        if (trash.isNotEmpty)
          IconSquareButton.action(
            AppActions.emptyTrash,
            color: context.theme.danger,
            onPressed: () => _empty(context, trash.length),
          ),
      ],
      child: trash.isEmpty
          ? const EmptyState(
              icon: AppIcon.trash,
              title: 'Trash is empty',
              message:
                  'Accounts you delete wait here until you restore them or '
                  'delete them forever.',
            )
          : ListView(
              children: [
                ResponsiveBody(
                  child: Column(
                    spacing: Space.xs,
                    children: [for (final item in trash) _TrashTile(item)],
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _empty(BuildContext context, int count) async {
    final app = AppScope.appOf(context);
    final sure = await confirm(
      context,
      title: 'Empty trash?',
      message:
          "${countLabel(count, 'account')} will be gone for good. This can't "
          'be undone.',
      action: AppActions.emptyTrash.label,
      destructive: true,
    );
    if (sure && context.mounted) {
      await runAction(context, app.accountActions.emptyTrash);
    }
  }
}

class _TrashTile extends StatelessWidget {
  const _TrashTile(this.item);

  final TrashedAccount item;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final account = item.account;
    final name = account.issuer.isEmpty ? account.label : account.issuer;
    final deleted = relativeTime(context, item.deletedAt, app.now());
    return ListTile(
      leading: MonogramTile(text: name, color: account.color),
      title: Text(name),
      subtitle: Text(
        account.issuer.isEmpty || account.label.isEmpty
            ? 'Deleted $deleted'
            : '${account.label}, deleted $deleted',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '${AppActions.restore.label} $name',
            icon: Icon(AppActions.restore.icon.data),
            onPressed: () => runAction(context, () async {
              final back = await app.accountActions.restore(account.id);
              if (!back) throw AppError.duplicate;
            }, done: '$name restored'),
          ),
          IconButton(
            tooltip: '${AppActions.deleteForever.label}: $name',
            icon: Icon(AppActions.deleteForever.icon.data),
            onPressed: () => _deleteForever(context, name),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteForever(BuildContext context, String name) async {
    final app = AppScope.appOf(context);
    final sure = await confirm(
      context,
      title: 'Delete $name forever?',
      message: "The account will be gone for good. This can't be undone.",
      action: AppActions.deleteForever.label,
      destructive: true,
    );
    if (sure && context.mounted) {
      await runAction(
        context,
        () => app.accountActions.deleteForever(item.account.id),
      );
    }
  }
}
