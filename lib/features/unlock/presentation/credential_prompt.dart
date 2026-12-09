import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../vault/domain/vault.dart';
import '../data/secure_key_store.dart';

/// A passphrase input with password-manager hints and no autocorrect.
class CredentialField extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextEditingController? controller;
  final String label;
  final String? errorText;
  final bool visible;
  final bool autofocus;

  const CredentialField({
    super.key,
    required this.onChanged,
    this.onSubmitted,
    this.controller,
    this.label = 'Vault passphrase',
    this.errorText,
    this.visible = false,
    this.autofocus = true,
  });

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    obscureText: !visible,
    autocorrect: false,
    enableSuggestions: false,
    autofillHints: const [AutofillHints.password],
    decoration: InputDecoration(labelText: label, errorText: errorText),
    onChanged: onChanged,
    onSubmitted: onSubmitted,
  );
}

/// Asks for a passphrase. With [create], suggests a generated one, enforces
/// the passphrase rule and asks for confirmation. Resolves null on cancel.
Future<String?> askCredential(
  BuildContext context, {
  required String title,
  required String message,
  String label = 'Vault passphrase',
  bool create = false,
  bool generatedOnly = false,
  String action = 'Continue',
}) => showDialog<String>(
  context: context,
  builder: (_) => _CredentialDialog(
    title: title,
    message: message,
    label: label,
    create: create,
    generatedOnly: generatedOnly,
    action: action,
  ),
);

class _CredentialDialog extends StatefulWidget {
  final String title;
  final String message;
  final String label;
  final bool create;
  final bool generatedOnly;
  final String action;

  const _CredentialDialog({
    required this.title,
    required this.message,
    required this.label,
    required this.create,
    required this.generatedOnly,
    required this.action,
  });

  @override
  State<_CredentialDialog> createState() => _CredentialDialogState();
}

class _CredentialDialogState extends State<_CredentialDialog> {
  late final _value = TextEditingController(
    text: widget.create ? newPassphrase() : '',
  );
  String _confirmation = '';
  late bool _visible = widget.create;

  bool get _valid => widget.create
      ? isStrongPassphrase(_value.text) && _value.text == _confirmation
      : _value.text.isNotEmpty;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _submit() {
    if (_valid) Navigator.pop(context, _value.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          if (widget.generatedOnly)
            SelectableText(_value.text, style: context.theme.mono(size: 16))
          else
            CredentialField(
              controller: _value,
              label: widget.label,
              visible: _visible,
              errorText: widget.create && !isStrongPassphrase(_value.text)
                  ? passphraseRule
                  : null,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
          if (widget.create) ...[
            if (!widget.generatedOnly)
              TextButton(
                onPressed: () => setState(() => _visible = !_visible),
                child: Text(_visible ? 'Hide passphrase' : 'Show passphrase'),
              ),
            CredentialField(
              label: 'Confirm ${widget.label.toLowerCase()}',
              autofocus: widget.generatedOnly,
              onChanged: (value) => setState(() => _confirmation = value),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _valid ? _submit : null,
        child: Text(widget.action),
      ),
    ],
  );
}

/// Asks for the open vault's passphrase before revealing a setup key.
Future<bool> confirmVaultAccess(BuildContext context) async {
  final app = AppScope.appOf(context);
  final id = app.activeId;
  final credential = await askCredential(
    context,
    title: 'Confirm access',
    message: 'Enter your vault passphrase to access the setup key.',
  );
  if (credential == null || !context.mounted || app.activeId != id) {
    return false;
  }
  if (await app.confirmPassphrase(credential)) return context.mounted;
  if (context.mounted) {
    showAppToast(context, 'Could not verify the passphrase');
  }
  return false;
}

/// Offers to cache the open vault's key behind biometric unlock.
Future<void> offerBiometricUnlock(
  BuildContext context, {
  bool reportUnavailable = false,
}) async {
  final app = AppScope.appOf(context);
  await runAction(
    context,
    () => app.enrollBiometric(() async {
      final available =
          SecureKeyStore.supportsBiometricCache &&
          await Biometric.instance.isAvailable();
      if (!context.mounted) return false;
      if (!available) {
        if (reportUnavailable) {
          showAppToast(context, 'Biometric unlock is unavailable');
        }
        return false;
      }
      final consent = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: const Text('Enable biometric unlock?'),
          content: const Text(
            'Biometric unlock saves a copy of your vault’s encryption key in '
            'your device’s secure storage, such as Apple Keychain. Enabling '
            'it means trusting your operating system to protect that copy. '
            'Bitanon does not store your passphrase. Turning off biometric unlock '
            'in Settings removes the cached key.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Continue with passphrase'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Enable biometric unlock'),
            ),
          ],
        ),
      );
      return consent == true &&
          context.mounted &&
          await Biometric.instance.authenticate(
            reason: 'Enable biometric unlock',
          );
    }),
    failed: 'Could not enable biometric unlock',
  );
}
