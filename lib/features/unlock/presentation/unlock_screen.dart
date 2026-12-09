import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/widgets.dart';
import '../../vault/presentation/vault_screen.dart';
import 'credential_prompt.dart';

/// The lock gate for one vault. The right passphrase (or biometrics, if
/// enabled for that vault) decrypts it and opens the vault above the chooser.
/// Each failed attempt doubles the wait before the next one.
class UnlockScreen extends StatefulWidget {
  final String vaultId;

  const UnlockScreen({super.key, required this.vaultId});

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  bool _enabled = false;
  bool _authenticating = false;
  bool _checking = false;
  String _passphrase = '';
  String? _error;
  DateTime? _retryAfter;
  int _failures = 0;

  @override
  void initState() {
    super.initState();
    // Offer biometric immediately if it is set up for this vault.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final app = AppScope.appOf(context);
      final enabled = await app.biometricEnabledFor(widget.vaultId);
      if (!mounted || !enabled || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      setState(() => _enabled = true);
      await _biometric();
    });
  }

  bool _isCurrent() => mounted && ModalRoute.of(context)?.isCurrent == true;

  void _open() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    // Replace the unlock screen so Back from the vault returns to the chooser.
    Navigator.pushReplacement(context, appRoute(const VaultScreen()));
  }

  Future<void> _biometric() async {
    if (_authenticating || !_enabled) return;
    _authenticating = true;
    final app = AppScope.appOf(context);
    try {
      if (!_isCurrent()) return;
      if (await app.unlockWithCachedKey(
        widget.vaultId,
        stillRequested: _isCurrent,
      )) {
        _open();
      }
    } finally {
      _authenticating = false;
    }
  }

  Future<void> _unlockWithPassphrase() async {
    if (_checking || _passphrase.isEmpty) return;
    final retry = _retryAfter;
    if (retry != null && DateTime.now().isBefore(retry)) return;
    final app = AppScope.appOf(context);
    setState(() {
      _checking = true;
      _error = null;
    });
    final ok = await app.unlock(
      widget.vaultId,
      _passphrase,
      stillRequested: _isCurrent,
    );
    if (!mounted) return;
    if (ok) {
      _open();
      return;
    }
    final delay = Duration(seconds: 1 << _failures.clamp(0, 5));
    _failures++;
    setState(() {
      _error = 'Could not unlock. Try again in ${delay.inSeconds}s.';
      _retryAfter = DateTime.now().add(delay);
    });
    await Future<void>.delayed(delay);
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.appOf(context);
    final name = app.vaultById(widget.vaultId)?.name ?? 'vault';
    return GradientScaffold(
      maxWidth: 440,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Unlock $name',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                CredentialField(
                  onChanged: (value) => setState(() => _passphrase = value),
                  errorText: _error,
                  onSubmitted: (_) => _unlockWithPassphrase(),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _checking || _passphrase.isEmpty
                      ? null
                      : _unlockWithPassphrase,
                  child: const Text('Unlock'),
                ),
                if (_enabled)
                  TextButton(
                    onPressed: _biometric,
                    child: const Text('Unlock with biometrics'),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
