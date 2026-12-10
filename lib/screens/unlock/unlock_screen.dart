import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_scope.dart';
import '../../models/app_error.dart';
import '../../shared/app_icons.dart';
import '../../shared/forms.dart';
import '../../shared/layout.dart';
import '../../shared/overlays.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/brand_bar.dart';
import '../../shared/widgets/passphrase/passphrase_field.dart';
import '../../shared/widgets/vault_seal.dart';
import '../../utils/app_ticker.dart';
import '../../utils/format.dart';

/// The lock on the whole app: the seal, the passphrase and biometrics when
/// they are on. After a wrong passphrase the app waits a little longer each
/// time, even if it restarts.
class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key});

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _passphrase = TextEditingController();
  var _biometricBusy = false;

  /// Whether this screen still shows, so an unlock finishing late doesn't
  /// open the app behind a lock that came meanwhile.
  bool _stillWanted() => mounted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && AppScope.appOf(context).biometricReady) {
        _unlockWithBiometrics();
      }
    });
  }

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  Future<void> _unlockWithBiometrics() async {
    if (_biometricBusy) return;
    setState(() => _biometricBusy = true);
    final app = AppScope.appOf(context);
    try {
      await app.session.unlockWithCachedKey(stillRequested: _stillWanted);
    } catch (error) {
      // The passphrase still works. A key that is gone was forgotten, so
      // biometric unlock is off now.
      if (mounted && identical(error, AppError.biometricStopped)) {
        showSnack(context, AppError.biometricStopped.message);
      }
    } finally {
      if (mounted) setState(() => _biometricBusy = false);
    }
  }

  Future<void> _unlock() async {
    final session = AppScope.appOf(context).session;
    await session.unlock(_passphrase.text, stillRequested: _stillWanted);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, 0),
        child: BrandBar(),
      ),
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AppForm(onSubmit: _unlock, child: _body()),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _body() => Builder(
    builder: (context) {
      final theme = context.theme;
      final busy = AppForm.of(context).busy || _biometricBusy;
      final compact = context.windowSize == WindowSize.compact;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Center(
            child: VaultSeal(
              color: theme.ring,
              turning: busy,
              size: compact ? 200 : 248,
            ),
          ),
          const SizedBox(height: Space.sm),
          Semantics(
            container: true,
            header: true,
            child: Text(
              'Unlock Bitanon',
              textAlign: TextAlign.center,
              style: theme.display.copyWith(fontSize: 28),
            ),
          ),
          Text(
            'Enter your passphrase to open your vaults.',
            textAlign: TextAlign.center,
            style: theme.body,
          ),
          const SizedBox(height: Space.xs),
          PassphraseField(controller: _passphrase),
          const FormErrorText(),
          const _Wait(),
          const SubmitButton('Unlock', icon: AppIcon.unlocked),
          if (AppScope.appOf(context).biometricReady)
            OutlinedButton.icon(
              icon: Icon(AppIcon.biometric.data),
              label: const Text('Use biometrics'),
              onPressed: busy ? null : _unlockWithBiometrics,
            ),
          const SizedBox(height: Space.sm),
          Text(
            'Your passphrase never leaves this device.',
            textAlign: TextAlign.center,
            style: theme.caption,
          ),
        ],
      );
    },
  );
}

/// How long until another passphrase can be tried, while the app waits.
class _Wait extends StatelessWidget {
  const _Wait();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appTick,
    builder: (context, _, _) {
      final left = AppScope.appOf(context).session.wait;
      if (left <= Duration.zero) return const SizedBox.shrink();
      return Text(
        'Try again in ${countdown(left, roundUp: true)}',
        style: context.theme.secondary,
      );
    },
  );
}
