import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../../shared/widgets.dart';
import '../../backup/presentation/backup_actions.dart';
import '../../vault/domain/vault.dart';
import '../../vault/presentation/vault_screen.dart';
import 'credential_prompt.dart';
import 'onboarding_screen.dart';

/// First-run flow: Onboarding → Name vault → Choose passphrase → Vault.
///
/// With [showOnboarding] false it skips straight to naming the vault, which is
/// used after the last vault is deleted.
class SetupFlow extends StatelessWidget {
  final bool showOnboarding;

  const SetupFlow({super.key, this.showOnboarding = true});

  @override
  Widget build(BuildContext context) {
    Future<void> restore(BuildContext context) async {
      final app = AppScope.appOf(context);
      await importVaultBackup(context);
      if (!context.mounted || !app.hasVaults) return;
      Navigator.pushAndRemoveUntil(
        context,
        appRoute(AppScope.rootOf(context)),
        (_) => false,
      );
    }

    final nameScreen = VaultNameScreen(onRestore: restore);
    if (!showOnboarding) return nameScreen;
    return OnboardingScreen(
      onDone: () => Navigator.push(context, appRoute(nameScreen)),
      onRestore: restore,
    );
  }
}

/// Asks for a passphrase, creates the vault [name] and opens it above the
/// vault chooser. Does nothing if the prompt is dismissed.
Future<void> createVaultWithPassphrase(
  BuildContext context,
  String name,
) async {
  final app = AppScope.appOf(context);
  final passphrase = await askCredential(
    context,
    title: 'Protect $name',
    message:
        'Save this passphrase somewhere safe. Use the suggested passphrase '
        'or choose your own. You need it to open this vault and its '
        'backups. It cannot be recovered.',
    create: true,
  );
  if (passphrase == null || !context.mounted) return;
  final created = await runAction(
    context,
    () => app.createVault(name, passphrase),
    failed: 'Could not create the vault',
  );
  if (!created || !context.mounted || !app.isUnlocked) return;
  await offerBiometricUnlock(context);
  if (context.mounted && app.isUnlocked) openVaultAboveChooser(context);
}

/// First-run step that names the new vault, pre-filled with [defaultVaultName].
class VaultNameScreen extends StatefulWidget {
  final Future<void> Function(BuildContext) onRestore;

  const VaultNameScreen({super.key, required this.onRestore});

  @override
  State<VaultNameScreen> createState() => _VaultNameScreenState();
}

class _VaultNameScreenState extends State<VaultNameScreen> {
  final _name = TextEditingController(text: defaultVaultName);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final name = _name.text.trim();
    if (_busy || validateVaultName(name) != null) return;
    await _run(() => createVaultWithPassphrase(context, name));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return GradientScaffold(
      maxWidth: 520,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 40, 26, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      Text(
                        'Name your vault',
                        textAlign: TextAlign.center,
                        style: theme.ui(size: 26, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: Text(
                          'Choose a name you\'ll recognize, like Personal or Work.',
                          textAlign: TextAlign.center,
                          style: theme.ui(
                            size: 14.5,
                            weight: FontWeight.w400,
                            color: theme.muted,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      TextField(
                        controller: _name,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        maxLength: vaultNameMaxLength,
                        style: theme.ui(size: 17, weight: FontWeight.w600),
                        textAlign: TextAlign.center,
                        onSubmitted: (_) => _next(),
                        decoration: const InputDecoration(
                          counterText: '',
                          hintText: defaultVaultName,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: _name,
              builder: (context, _) => FilledButton(
                onPressed: _busy || validateVaultName(_name.text) != null
                    ? null
                    : _next,
                child: const Text('Continue'),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.restore),
              label: const Text('Restore from backup'),
              onPressed: _busy
                  ? null
                  : () => _run(() => widget.onRestore(context)),
            ),
          ],
        ),
      ),
    );
  }
}
