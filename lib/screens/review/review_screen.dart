import 'package:material_ui/material_ui.dart';

import '../../logic/import/import_marks.dart';
import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../models/account.dart';
import '../../models/app_error.dart';
import '../../shared/app_icons.dart';
import '../../shared/forms.dart';
import '../../shared/layout.dart';
import '../../shared/overlays.dart';
import '../../shared/prompts/rename_account_prompt.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/pages.dart';
import '../../utils/format.dart';
import 'review_tile.dart';

/// Lets the user tick which accounts to add and rename them first.
/// Accounts already in the vault are marked and can't be ticked; ones this
/// vault deleted start unticked.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.page});

  /// The accounts found and where they came from.
  final ReviewPage page;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final List<Account> _items = [...widget.page.found];

  /// How each account stands against the vault, from when the list opened.
  late final ImportMarks _marks;

  /// The ticked accounts, by ID.
  late final Set<String> _chosen;
  var _started = false;

  /// The vault on screen when the list opened, which the accounts join.
  late final String? _vaultId = AppScope.shellOf(context).vaultId;

  /// Marks duplicates and deleted accounts once, from the vault as it was
  /// when the list opened.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _marks = importMarks(
      AppScope.appOf(context).contentsOf(_vaultId),
      _items,
    );
    _chosen = {..._marks.chosen};
  }

  Future<void> _add() async {
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final root = Navigator.of(context, rootNavigator: true).context;
    final vaultId = _vaultId ?? (throw AppError.staleRevision);
    final added = await app.accountActions.import(vaultId, [
      for (final account in _items)
        if (_chosen.contains(account.id)) account,
    ]);
    shell.close<ReviewPage>();
    if (!root.mounted) return;
    showSnack(root, '${countLabel(added, 'account')} added');
    if (widget.page.plainFile) await _remindToDelete(root);
  }

  Future<void> _rename(int index) async {
    final renamed = await renameAccount(context, _items[index]);
    if (renamed != null) setState(() => _items[index] = renamed);
  }

  @override
  Widget build(BuildContext context) {
    final count = _chosen.length;
    final notes = [
      ?widget.page.notice,
      if (widget.page.skipped case final skipped when skipped > 0)
        "${countLabel(skipped, 'account')} couldn't be read and "
            '${skipped == 1 ? 'was' : 'were'} left out.',
    ];
    return BackPage(
      title: 'Review accounts',
      subtitle: widget.page.source,
      child: _items.isEmpty
          ? const EmptyState(
              icon: AppIcon.fileImport,
              title: 'Nothing to add',
              message: 'This holds no account Bitanon can add.',
            )
          : AppForm(
              onSubmit: _add,
              child: ListView(
                children: [
                  ResponsiveBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Space.sm,
                      children: [
                        for (final note in notes)
                          Text(note, style: context.theme.secondary),
                        for (final (i, account) in _items.indexed)
                          ReviewTile(
                            account: account,
                            chosen: _chosen.contains(account.id),
                            held: _marks.held.contains(account.id),
                            repeat: _marks.repeats.contains(account.id),
                            deleted: _marks.deleted.contains(account.id),
                            onChanged: (on) => setState(
                              () => on
                                  ? _chosen.add(account.id)
                                  : _chosen.remove(account.id),
                            ),
                            onRename: () => _rename(i),
                          ),
                        const SizedBox(height: Space.sm),
                        if (count > 0)
                          SubmitButton(
                            'Add ${countLabel(count, 'account')}',
                            icon: AppIcon.add,
                          )
                        else if (_marks.held.length == _items.length) ...[
                          Text(
                            'Every account here is already in this vault.',
                            style: context.theme.secondary,
                          ),
                          OutlinedButton(
                            onPressed: () => Navigator.maybePop(context),
                            child: const Text('Close'),
                          ),
                        ] else
                          const FilledButton(
                            onPressed: null,
                            child: Text('Select the accounts to add'),
                          ),
                        const SizedBox(height: Space.xl),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

Future<void> _remindToDelete(BuildContext context) => showAdaptive<void>(
  context,
  title: 'Delete the export file',
  message:
      'The file you imported holds your setup keys without encryption. '
      'Delete it now, and empty any trash or downloads folder it passed '
      'through.',
  builder: (context) => Align(
    alignment: Alignment.centerRight,
    child: FilledButton(
      autofocus: true,
      onPressed: () => Navigator.pop(context),
      child: const Text('I will delete it'),
    ),
  ),
);
