import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../../../shared/widgets/gradient_scaffold.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../../shared/widgets/toast.dart';
import '../../domain/manual_account.dart';
import '../../domain/otpauth.dart';
import '../../domain/totp.dart';
import '../../domain/totp_cache.dart';
import 'manual_add_form.dart';
import 'manual_add_preview.dart';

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
    if (text.toLowerCase().startsWith('otpauth://')) {
      final acct = OtpAuth.parse(text);
      if (acct != null) {
        _secret.removeListener(_onSecretChanged);
        setState(() {
          _issuer.text = acct.issuer;
          _label.text = acct.label;
          _secret.text = acct.secret;
          _digits = acct.digits;
          _period = acct.period;
          _alg = acct.algorithm;
          _adv =
              acct.digits != 6 ||
              acct.period != 30 ||
              acct.algorithm != 'SHA-1';
        });
        _secret.addListener(_onSecretChanged);
        return;
      }
    }
    setState(() {});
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

  Future<void> _add(AppTheme theme) async {
    final app = AppScope.appOf(context);
    final acct = manualAccount(
      issuerInput: _issuer.text,
      labelInput: _label.text,
      secretInput: _secret.text,
      period: _period,
      digits: _digits,
      algorithm: _alg,
    );
    try {
      await app.addAccount(acct);
    } catch (_) {
      if (mounted) showAppToast(context, theme, 'Could not save account');
      return;
    }
    if (!mounted) return;
    Navigator.popUntil(context, (r) => r.isFirst);
    showAppToast(context, theme, '${acct.issuer} added');
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppScope.themeOf(context);
    return GradientScaffold(
      theme: theme,
      child: Column(
        children: [
          ScreenHeader(
            theme: theme,
            title: 'Enter manually',
            onBack: () => Navigator.pop(context),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
              children: [
                ManualAddPreview(
                  cache: _previewCache,
                  theme: theme,
                  valid: _valid,
                  secretText: _secret.text,
                  period: _period,
                  digits: _digits,
                  alg: _alg,
                ),
                const SizedBox(height: 20),
                ManualAddFormFields(
                  theme: theme,
                  issuerCtrl: _issuer,
                  labelCtrl: _label,
                  secretCtrl: _secret,
                  adv: _adv,
                  alg: _alg,
                  digits: _digits,
                  period: _period,
                  onToggleAdv: () => setState(() => _adv = !_adv),
                  onAlgChanged: (v) => setState(() => _alg = v),
                  onDigitsChanged: (v) => setState(() => _digits = v),
                  onPeriodChanged: (v) => setState(() => _period = v),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  theme: theme,
                  icon: 'check',
                  label: 'Add account',
                  disabled: !_valid,
                  onPressed: () => _add(theme),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
