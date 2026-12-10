import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/errors.dart';
import '../../../shared/format.dart';
import '../../../shared/forms.dart';
import '../../../shared/layout.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets/basics.dart';
import '../../../shared/widgets/vault_seal.dart';
import '../../vault/domain/vault.dart';
import '../data/secure_key_store.dart';
import 'credential_prompt.dart';

/// The lock on one vault: the seal in the vault's color, the passphrase
/// and biometrics when the vault uses them. After a wrong passphrase the
/// vault waits a little longer each time, even if this screen closes.
class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key, required this.vault, this.canGoBack = true});

  final VaultRecord vault;
  final bool canGoBack;

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _passphrase = TextEditingController();
  var _biometricBusy = false;

  bool get _biometric =>
      widget.vault.biometric && SecureKeyStore.supportsBiometricCache;

  /// Whether the shell still shows this vault, so an unlock finishing late
  /// doesn't open a vault the user left.
  bool _stillWanted() =>
      mounted && AppScope.shellOf(context).vaultId == widget.vault.id;

  @override
  void initState() {
    super.initState();
    if (_biometric) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _unlockWithBiometrics(),
      );
    }
  }

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  Future<void> _unlockWithBiometrics() async {
    if (_biometricBusy || !_stillWanted()) return;
    setState(() => _biometricBusy = true);
    final app = AppScope.appOf(context);
    try {
      await app.session.unlockWithCachedKey(
        widget.vault.id,
        stillRequested: _stillWanted,
      );
    } catch (_) {
      // The passphrase still works.
    } finally {
      if (mounted) setState(() => _biometricBusy = false);
    }
    // A key that is gone was forgotten, so the record now says off.
    if (mounted && app.vaultById(widget.vault.id)?.biometric == false) {
      showSnack(
        context,
        'Biometric unlock stopped working for this vault and is now off. '
        'Enter the passphrase, then turn it on again in Settings.',
      );
    }
  }

  Future<void> _unlock() async {
    final session = AppScope.appOf(context).session;
    if (session.waitFor(widget.vault.id) > Duration.zero) {
      throw AppError.tooManyTries;
    }
    await session.unlock(
      widget.vault.id,
      _passphrase.text,
      stillRequested: _stillWanted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final compact = context.windowSize == WindowSize.compact;
    return Stack(
      children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AppForm(onSubmit: _unlock, child: _body(theme, compact)),
            ),
          ),
        ),
        if (widget.canGoBack)
          Positioned(
            left: Space.lg,
            top: Space.sm,
            child: IconSquareButton(
              icon: AppIcon.back,
              tooltip: 'All vaults',
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
      ],
    );
  }

  Widget _body(AppTheme theme, bool compact) => Builder(
    builder: (context) {
      final busy = AppForm.of(context).busy || _biometricBusy;
      return AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.md,
          children: [
            Center(
              child: VaultSeal(
                color: vaultColor(widget.vault.id),
                turning: busy,
                size: compact ? 200 : 248,
              ),
            ),
            const SizedBox(height: Space.sm),
            Semantics(
              container: true,
              header: true,
              child: Text(
                'Unlock ${widget.vault.name}',
                textAlign: TextAlign.center,
                style: theme.display.copyWith(fontSize: 28),
              ),
            ),
            Text(
              "Enter this vault's passphrase.",
              textAlign: TextAlign.center,
              style: theme.body,
            ),
            const SizedBox(height: Space.xs),
            PassphraseField(controller: _passphrase),
            const FormErrorText(),
            _Wait(widget.vault.id),
            const SubmitButton('Unlock', icon: AppIcon.unlocked),
            if (_biometric)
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
        ),
      );
    },
  );
}

/// How long until another passphrase can be tried, while the vault waits.
class _Wait extends StatelessWidget {
  const _Wait(this.vaultId);

  final String vaultId;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appTick,
    builder: (context, _, _) {
      final left = AppScope.appOf(context).session.waitFor(vaultId);
      if (left <= Duration.zero) return const SizedBox.shrink();
      return Text(
        'Try again in ${countdown(left, roundUp: true)}',
        style: context.theme.secondary,
      );
    },
  );
}
