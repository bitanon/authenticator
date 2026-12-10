import 'package:material_ui/material_ui.dart';

import '../../../app/app_actions.dart';
import '../../../app/app_scope.dart';
import '../../../shared/errors.dart';
import '../../../shared/forms.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../accounts/domain/account.dart';
import '../../unlock/presentation/biometric_option.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../domain/vault.dart';

/// Copies or moves [account] to another vault, once that vault's passphrase
/// is entered or, when its biometric unlock is on, a biometric check passes.
Future<void> moveOrCopyAccount(BuildContext context, Account account) async {
  final app = AppScope.appOf(context);
  final targets = [
    for (final vault in app.vaults)
      if (vault.id != app.openId) vault,
  ];
  if (targets.isEmpty) {
    showSnack(context, 'Create another vault first.');
    return;
  }
  final done = await showAdaptive<String>(
    context,
    title: '${AppActions.move.label} ${account.name}',
    message: 'Choose a vault and enter its passphrase.',
    builder: (context) => _TransferForm(account: account, targets: targets),
  );
  if (done != null && context.mounted) showSnack(context, done);
}

class _TransferForm extends StatefulWidget {
  const _TransferForm({required this.account, required this.targets});

  final Account account;
  final List<VaultRecord> targets;

  @override
  State<_TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends State<_TransferForm> {
  final _passphrase = TextEditingController();
  late VaultRecord _target = widget.targets.first;
  var _move = false;

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  /// Copies or moves the account once [passphrase] opens the target, or
  /// with a null [passphrase] once a biometric check passes.
  Future<void> _transfer(String? passphrase) async {
    final app = AppScope.appOf(context);
    final done = await app.accountActions.transfer(
      widget.account.id,
      targetId: _target.id,
      passphrase: passphrase,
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
    onSubmit: () => _transfer(_passphrase.text),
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
                    color: vaultColor(vault.id, vault.color),
                    size: 32,
                  ),
                  title: Text(vault.name),
                ),
            ],
          ),
        ),
        PassphraseField(
          controller: _passphrase,
          label: 'Passphrase of ${_target.name}',
        ),
        if (biometricsReady(context, _target.id))
          BiometricOption(
            label: _move ? 'Move with biometrics' : 'Copy with biometrics',
            onPassed: () => _transfer(null),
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
