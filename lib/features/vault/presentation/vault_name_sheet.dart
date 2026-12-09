import 'package:material_ui/material_ui.dart';

import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../domain/vault.dart';

/// Shows a sheet to create or rename a vault. Returns the chosen name, or null
/// when dismissed. The caller decides what to do with the name.
Future<String?> showVaultNameSheet({
  required BuildContext context,
  required String title,
  required String actionLabel,
  String initial = '',
  Iterable<String> existing = const [],
}) => showAppSheet<String>(
  context: context,
  title: title,
  builder: (ctx) => _VaultNameForm(
    initial: initial,
    existing: existing,
    actionLabel: actionLabel,
  ),
);

class _VaultNameForm extends StatefulWidget {
  final String initial;
  final Iterable<String> existing;
  final String actionLabel;

  const _VaultNameForm({
    required this.initial,
    required this.existing,
    required this.actionLabel,
  });

  @override
  State<_VaultNameForm> createState() => _VaultNameFormState();
}

class _VaultNameFormState extends State<_VaultNameForm> {
  late final _name = TextEditingController(text: widget.initial);

  /// Set after the first submit attempt so errors only show once the user has
  /// tried to continue, not while they are still typing the first characters.
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _resolvedName {
    final text = _name.text.trim();
    return text.isEmpty ? defaultVaultName : text;
  }

  String? get _error =>
      validateVaultName(_resolvedName, existing: widget.existing);

  void _submit() {
    setState(() => _submitted = true);
    if (_error == null) Navigator.pop(context, _resolvedName);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _name,
    builder: (context, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        TextField(
          controller: _name,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'Vault name',
            hintText: defaultVaultName,
            fillColor: context.theme.surface2,
            errorText: _submitted ? _error : null,
          ),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.check_rounded),
          label: Text(widget.actionLabel),
          onPressed: _submit,
        ),
      ],
    ),
  );
}
