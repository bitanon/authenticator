import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../app/shell/shell_state.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/errors.dart';
import '../../../shared/forms.dart';
import '../../../shared/layout.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/pages.dart';
import '../../../vault/model/account.dart';
import '../../../vault/model/otp_rules.dart';
import '../domain/otpauth.dart';

const manualAddPage = ShellPage('manual-add', _build, ofVault: true);

Widget _build(BuildContext context) => const ManualAddScreen();

/// Adds an account from its setup key. Pasting an `otpauth://` link fills
/// in every field.
class ManualAddScreen extends StatefulWidget {
  const ManualAddScreen({super.key});

  @override
  State<ManualAddScreen> createState() => _ManualAddScreenState();
}

class _ManualAddScreenState extends State<ManualAddScreen> {
  final _issuer = TextEditingController();
  final _label = TextEditingController();
  final _secret = TextEditingController();
  final _period = TextEditingController(text: '${OtpRules.defaultPeriod}');
  final _counter = TextEditingController(text: '0');
  var _kind = OtpKind.totp;
  var _algorithm = OtpRules.algorithms.first;
  var _digits = OtpRules.digitOptions.first;
  var _more = false;

  @override
  void initState() {
    super.initState();
    _secret.addListener(_readLink);
  }

  /// Fills in the fields from a pasted setup link.
  void _readLink() {
    final text = _secret.text.trim();
    if (!text.toLowerCase().startsWith('otpauth://')) return;
    final account = OtpAuth.parse(text);
    if (account == null) return;
    setState(() {
      _issuer.text = account.issuer;
      _label.text = account.label;
      _secret.text = account.secret;
      _kind = account.kind;
      _algorithm = account.algorithm;
      // Steam's five digits aren't a choice for the other types.
      _digits = account.kind == OtpKind.steam
          ? OtpRules.digitOptions.first
          : account.digits;
      _period.text = '${account.period}';
      _counter.text = '${account.counter}';
      _more =
          account.algorithm != OtpRules.algorithms.first ||
          account.period != OtpRules.defaultPeriod ||
          (account.kind != OtpKind.steam && account.digits != 6);
    });
  }

  @override
  void dispose() {
    for (final field in [_issuer, _label, _secret, _period, _counter]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _add() async {
    final steam = _kind == OtpKind.steam;
    final account = OtpAuth.createAccount(
      kind: _kind,
      issuer: _issuer.text,
      label: _label.text,
      secret: _secret.text,
      algorithm: steam ? OtpRules.algorithms.first : _algorithm,
      digits: steam ? OtpRules.steamDigits : _digits,
      period: _kind == OtpKind.totp
          ? int.parse(_period.text.trim())
          : OtpRules.defaultPeriod,
      counter: _kind == OtpKind.hotp ? int.parse(_counter.text.trim()) : 0,
    );
    final app = AppScope.appOf(context);
    final shell = AppScope.shellOf(context);
    final vaultId = shownVaultId(context);
    if (!await app.accountActions.add(vaultId, account)) {
      throw AppError.duplicate;
    }
    if (!mounted) return;
    showSnack(context, '${account.name} added');
    shell.close(manualAddPage.name);
  }

  @override
  Widget build(BuildContext context) => BackPage(
    title: 'Enter a setup key',
    subtitle: 'Or paste a setup link',
    child: AppForm(
      onSubmit: _add,
      child: Builder(
        builder: (context) {
          void submit(String _) => AppForm.of(context).submit();
          return ListView(
            children: [
              ResponsiveBody(
                maxWidth: 520,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Space.lg,
                  children: [
                    ChoiceField<OtpKind>(
                      label: 'Type',
                      value: _kind,
                      options: const {
                        OtpKind.totp: 'Time-based',
                        OtpKind.hotp: 'Counter',
                        OtpKind.steam: 'Steam',
                      },
                      onChanged: (kind) => setState(() => _kind = kind),
                    ),
                    TextFormField(
                      controller: _issuer,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Service',
                        hintText: 'GitHub',
                      ),
                      validator: (_) =>
                          validateAccountName(_issuer.text, _label.text),
                      onFieldSubmitted: submit,
                    ),
                    TextFormField(
                      controller: _label,
                      decoration: const InputDecoration(
                        labelText: 'Account',
                        hintText: 'you@example.com',
                      ),
                      onFieldSubmitted: submit,
                    ),
                    TextFormField(
                      controller: _secret,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: context.theme.mono(15),
                      decoration: const InputDecoration(
                        labelText: 'Setup key',
                        hintText: 'JBSW Y3DP EHPK 3PXP',
                      ),
                      validator: (value) => validateSecret(value ?? ''),
                      onFieldSubmitted: submit,
                    ),
                    if (_kind == OtpKind.hotp)
                      TextFormField(
                        controller: _counter,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Counter'),
                        validator: (value) => validateCounter(value ?? ''),
                        onFieldSubmitted: submit,
                      ),
                    if (_kind != OtpKind.steam) ..._advanced(submit),
                    const FormErrorText(),
                    const SubmitButton('Add account', icon: AppIcon.add),
                    const SizedBox(height: Space.xl),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  List<Widget> _advanced(void Function(String) submit) => [
    if (!_more)
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => setState(() => _more = true),
          child: const Text('More options'),
        ),
      )
    else ...[
      ChoiceField<String>(
        label: 'Algorithm',
        value: _algorithm,
        options: {for (final name in OtpRules.algorithms) name: name},
        onChanged: (value) => setState(() => _algorithm = value),
      ),
      ChoiceField<int>(
        label: 'Digits',
        value: _digits,
        options: {for (final count in OtpRules.digitOptions) count: '$count'},
        onChanged: (value) => setState(() => _digits = value),
      ),
      if (_kind == OtpKind.totp)
        TextFormField(
          controller: _period,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Period',
            suffixText: 'seconds',
          ),
          validator: (value) => validatePeriod(value ?? ''),
          onFieldSubmitted: submit,
        ),
    ],
  ];
}
