import 'package:material_ui/material_ui.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../vault/model/account.dart';

/// One found account in the review list: a tick box, its name and a note
/// on why it can't be ticked or starts unticked.
class ReviewTile extends StatelessWidget {
  const ReviewTile({
    super.key,
    required this.account,
    required this.chosen,
    required this.held,
    required this.repeat,
    required this.deleted,
    required this.onChanged,
    required this.onRename,
  });

  final Account account;
  final bool chosen;
  final bool held;
  final bool repeat;
  final bool deleted;
  final ValueChanged<bool> onChanged;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final note = held
        ? (repeat ? 'Same as an account above' : 'Already in this vault')
        : deleted
        ? 'You deleted this from this vault. Select it to add it again.'
        : account.issuer.isEmpty
        ? null
        : account.label;
    return ListTile(
      enabled: !held,
      leading: Checkbox(
        value: chosen,
        onChanged: held ? null : (on) => onChanged(on ?? false),
      ),
      title: Row(
        spacing: Space.sm,
        children: [
          MonogramTile(text: account.name, color: account.color, size: 28),
          Expanded(child: Text(account.name)),
        ],
      ),
      subtitle: note == null ? null : Text(note),
      trailing: held
          ? null
          : IconButton(
              tooltip: 'Rename ${account.name}',
              icon: Icon(AppIcon.edit.data),
              onPressed: onRename,
            ),
      onTap: held ? null : () => onChanged(!chosen),
    );
  }
}
