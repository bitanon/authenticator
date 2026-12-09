import 'package:material_ui/material_ui.dart';

import '../../../shared/theme.dart';
import '../../../shared/widgets.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../application/vault_session.dart';
import '../domain/vault.dart';
import 'vaults_screen.dart';

/// The dialogs shown while vaults are merged or restored from a backup.
class VaultMergePrompts implements MergePrompts {
  final BuildContext context;

  const VaultMergePrompts({required this.context});

  Future<VaultRecord?> chooseDestination(
    VaultRecord source,
    List<VaultRecord> targets,
  ) => showDialog<VaultRecord>(
    context: context,
    builder: (ctx) => _MergeDialog(
      title: 'Choose a destination',
      description: 'Where should the accounts from "${source.name}" go?',
      icon: Icons.merge_type,
      children: [
        for (final target in targets)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: MonogramTile(
              text: target.name,
              color: vaultColor(target.id),
              size: 38,
              radius: 12,
            ),
            title: Text(target.name, style: ctx.theme.title),
            trailing: Icon(Icons.chevron_right, color: ctx.theme.muted),
            onTap: () => Navigator.pop(ctx, target),
          ),
      ],
    ),
  );

  /// Confirms moving [source] into [target], which removes the source vault.
  Future<bool> confirmLocalMerge(VaultRecord source, VaultRecord target) async {
    final choice = await _chooseAction(source, target, local: true);
    return choice == MergeChoice.merge;
  }

  @override
  Future<List<MergeChoice>?> chooseActions(
    List<({VaultRecord source, VaultRecord target})> collisions,
  ) async {
    final choices = <MergeChoice>[];
    for (final (:source, :target) in collisions) {
      final choice = await _chooseAction(source, target, local: false);
      if (choice == null) return null;
      choices.add(choice);
    }
    return choices;
  }

  Future<MergeChoice?> _chooseAction(
    VaultRecord source,
    VaultRecord target, {
    required bool local,
  }) async {
    if (!context.mounted) return null;
    final theme = context.theme;
    return showDialog<MergeChoice>(
      context: context,
      builder: (ctx) => _MergeDialog(
        icon: Icons.merge_type,
        title: local ? 'Merge vaults?' : 'Vault already exists',
        description: local
            ? 'After the accounts move, "${source.name}" will be removed from this device.'
            : 'Merge the accounts, keep a separate copy, or skip this vault.',
        children: [
          Container(
            decoration: theme.cardDecoration(fill: theme.surface2),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                VaultIdentity(
                  label: local ? 'From' : 'Backup',
                  name: source.name,
                  id: source.id,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: theme.border),
                ),
                VaultIdentity(
                  label: 'Destination',
                  name: target.name,
                  id: target.id,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, MergeChoice.merge),
            child: const Text('Merge accounts'),
          ),
          if (!local)
            TextButton(
              onPressed: () => Navigator.pop(ctx, MergeChoice.keepBoth),
              child: const Text('Keep a separate copy'),
            ),
          TextButton(
            onPressed: () =>
                Navigator.pop(ctx, local ? null : MergeChoice.skip),
            child: Text(local ? 'Cancel' : 'Skip this vault'),
          ),
        ],
      ),
    );
  }

  @override
  Future<bool> requestPassphrase(
    VaultRecord vault, {
    required bool destination,
    required Future<bool> Function(String passphrase) verify,
  }) async {
    if (!context.mounted) return false;
    var passphrase = '';
    var checking = false;
    String? error;
    final verified = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> submit() async {
            if (checking || passphrase.isEmpty) return;
            final submitted = passphrase;
            setState(() {
              checking = true;
              error = null;
            });
            String? failure;
            try {
              if (!await verify(submitted)) {
                failure = 'Check the passphrase and try again.';
              }
            } catch (_) {
              failure = 'Could not read this vault. Try again.';
            }
            if (!ctx.mounted || ModalRoute.of(ctx)?.isCurrent != true) return;
            if (failure == null) {
              Navigator.pop(ctx, true);
              return;
            }
            setState(() {
              checking = false;
              error = failure;
            });
          }

          return _MergeDialog(
            icon: Icons.lock_outline,
            title: 'Unlock "${vault.name}"',
            description: destination
                ? 'Enter the destination vault passphrase to add accounts.'
                : 'Use the passphrase for this vault.',
            children: [
              CredentialField(
                errorText: error,
                onChanged: (value) => setState(() {
                  passphrase = value;
                  error = null;
                }),
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: !checking && passphrase.isNotEmpty ? submit : null,
                child: Text(checking ? 'Checking…' : 'Unlock'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
    return verified == true;
  }
}

class _MergeDialog extends StatelessWidget {
  final IconData icon;
  final String title, description;
  final List<Widget> children;

  const _MergeDialog({
    required this.icon,
    required this.title,
    required this.description,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Dialog(
      backgroundColor: theme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: theme.borderHi),
      ),
      constraints: const BoxConstraints(maxWidth: 420),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconWell(icon: icon, size: 42),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, size: 19, color: theme.muted),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: theme.ui(
                size: 24,
                weight: FontWeight.w700,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: theme.ui(size: 14, height: 1.45, color: theme.muted),
            ),
            const SizedBox(height: 20),
            FilledButtonTheme(
              data: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  shape: rounded,
                ),
              ),
              child: TextButtonTheme(
                data: TextButtonThemeData(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.text,
                    shape: rounded,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
