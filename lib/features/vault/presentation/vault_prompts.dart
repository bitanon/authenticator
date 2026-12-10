import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/errors.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../vault/model/account.dart';
import '../../../vault/model/vault_data.dart';

/// Copies or moves [account] to another vault in use.
Future<void> moveOrCopyAccount(BuildContext context, Account account) async {
  final app = AppScope.appOf(context);
  final from = AppScope.shellOf(context).vaultId;
  final targets = [
    for (final vault in app.vaults)
      if (vault.id != from) vault,
  ];
  if (from == null) return;
  if (targets.isEmpty) {
    showSnack(context, 'Create another vault first.');
    return;
  }
  final done = await showAdaptive<String>(
    context,
    title: '${AppActions.move.label} ${account.name}',
    message: 'Choose a vault.',
    builder: (context) =>
        _TransferForm(from: from, account: account, targets: targets),
  );
  if (done != null && context.mounted) showSnack(context, done);
}

class _TransferForm extends StatefulWidget {
  const _TransferForm({
    required this.from,
    required this.account,
    required this.targets,
  });

  /// The vault the account is in now.
  final String from;
  final Account account;
  final List<Vault> targets;

  @override
  State<_TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends State<_TransferForm> {
  late Vault _target = widget.targets.first;
  var _move = false;

  Future<void> _transfer() async {
    final app = AppScope.appOf(context);
    final done = await app.accountActions.transfer(
      widget.from,
      widget.account.id,
      targetId: _target.id,
      move: _move,
    );
    if (!done) {
      throw AppError.invalidInput('${_target.name} already holds it.');
    }
    if (!mounted) return;
    final verb = _move ? 'moved' : 'copied';
    Navigator.pop(context, '${widget.account.name} $verb to ${_target.name}');
  }

  @override
  Widget build(BuildContext context) => AppForm(
    onSubmit: _transfer,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        ChoiceField<bool>(
          label: 'Keep a copy here?',
          value: _move,
          options: const {false: 'Copy', true: 'Move'},
          onChanged: (move) => setState(() => _move = move),
        ),
        RadioGroup<String>(
          groupValue: _target.id,
          onChanged: (id) => setState(
            () => _target = widget.targets.firstWhere((v) => v.id == id),
          ),
          child: Column(
            children: [
              for (final vault in widget.targets)
                RadioListTile<String>(
                  value: vault.id,
                  secondary: MonogramTile(
                    text: vault.name,
                    color: vaultColor(vault.id, vault.record.color),
                    size: 32,
                  ),
                  title: Text(vault.name),
                ),
            ],
          ),
        ),
        const FormErrorText(),
        PromptButtons(
          primary: SubmitButton(
            _move ? 'Move' : 'Copy',
            icon: AppActions.move.icon,
          ),
        ),
      ],
    ),
  );
}
