import 'package:material_ui/material_ui.dart';

import '../../../shared/theme.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets.dart';
import '../domain/otpauth.dart';
import '../domain/totp.dart';
import 'account_widgets.dart';

/// Adds an account from a typed setup key or pasted otpauth URL.
class ManualAddScreen extends StatefulWidget {
  const ManualAddScreen({super.key});

  @override
  State<ManualAddScreen> createState() => _ManualAddScreenState();
}

class _ManualAddScreenState extends State<ManualAddScreen> {
  final _issuer = TextEditingController();
  final _label = TextEditingController();
  final _secret = TextEditingController();
  final _previewCache = TotpCache();
  bool _adv = false;
  bool _saving = false;
  String _alg = 'SHA-1';
  int _digits = 6;
  int _period = 30;

  @override
  void initState() {
    super.initState();
    _issuer.addListener(() => setState(() {}));
    _label.addListener(() => setState(() {}));
    _secret.addListener(_onSecretChanged);
  }

  void _onSecretChanged() {
    final text = _secret.text.trim();
    final acct = text.toLowerCase().startsWith('otpauth://')
        ? OtpAuth.parse(text)
        : null;
    if (acct == null) return setState(() {});
    _secret.removeListener(_onSecretChanged);
    setState(() {
      _issuer.text = acct.issuer;
      _label.text = acct.label;
      _secret.text = acct.secret;
      _digits = acct.digits;
      _period = acct.period;
      _alg = acct.algorithm;
      _adv = acct.digits != 6 || acct.period != 30 || acct.algorithm != 'SHA-1';
    });
    _secret.addListener(_onSecretChanged);
  }

  @override
  void dispose() {
    _issuer.dispose();
    _label.dispose();
    _secret.dispose();
    super.dispose();
  }

  bool get _valid =>
      _issuer.text.trim().isNotEmpty && Totp.isValidSecret(_secret.text);

  Future<void> _add() async {
    final acct = manualAccount(
      issuerInput: _issuer.text,
      labelInput: _label.text,
      secretInput: _secret.text,
      period: _period,
      digits: _digits,
      algorithm: _alg,
    );
    setState(() => _saving = true);
    if (!await addAccountAndClose(context, acct) && mounted) {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    TextField field(TextEditingController c, String label, String hint) =>
        TextField(
          controller: c,
          style: c == _secret
              ? theme.mono(size: 15, letterSpacing: 1)
              : theme.ui(size: 15.5),
          decoration: InputDecoration(labelText: label, hintText: hint),
        );
    return BackPage(
      title: 'Enter manually',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: theme.cardDecoration(),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        'PREVIEW',
                        style: theme.ui(
                          size: 12,
                          weight: FontWeight.w600,
                          color: theme.dim,
                          letterSpacing: 1,
                        ),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: appTick,
                        builder: (context, _, _) => Text(
                          _valid
                              ? Totp.format(
                                  Totp.preview(
                                    _secret.text,
                                    _period,
                                    _digits,
                                    _alg,
                                    _previewCache,
                                  ),
                                )
                              : '••• •••',
                          style: theme.mono(
                            size: 30,
                            weight: FontWeight.w700,
                            letterSpacing: 4,
                            color: _valid ? theme.text : theme.dim,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_valid)
                  CountdownRing(period: _period)
                else
                  Icon(Icons.schedule, size: 28, color: theme.dim),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              field(_issuer, 'Service / Issuer', 'e.g. GitHub'),
              field(_label, 'Account name', 'e.g. you@email.com'),
              field(_secret, 'Secret key', 'Base32 key from the service'),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => setState(() => _adv = !_adv),
                  icon: AnimatedRotation(
                    turns: _adv ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                  label: const Text('Advanced options'),
                ),
              ),
              if (_adv) ...[
                ChoiceField(
                  label: 'Algorithm',
                  value: _alg,
                  options: {for (final a in Totp.algorithms) a: a},
                  onChanged: (v) => setState(() => _alg = v),
                ),
                ChoiceField(
                  label: 'Digits',
                  value: _digits,
                  options: {for (final d in Totp.digitOptions) d: '$d'},
                  onChanged: (v) => setState(() => _digits = v),
                ),
                ChoiceField(
                  label: 'Period (seconds)',
                  value: _period,
                  options: const {30: '30', 60: '60'},
                  onChanged: (v) => setState(() => _period = v),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            icon: const Icon(Icons.check_rounded),
            label: const Text('Add account'),
            onPressed: _saving || !_valid ? null : _add,
          ),
        ],
      ),
    );
  }
}
