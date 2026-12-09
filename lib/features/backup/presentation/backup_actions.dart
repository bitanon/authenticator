import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../../vault/data/vault_storage.dart';
import '../../vault/domain/vault.dart';
import '../../vault/presentation/vault_merge_sheet.dart';
import '../application/backup.dart';
import '../data/backup_file.dart';

/// Opens the backup sheet for the open vault when [vaultScope] is set, or for
/// all vaults otherwise.
void showBackupActions(BuildContext context, {bool vaultScope = false}) {
  final app = AppScope.appOf(context);
  final vault = vaultScope ? app.activeVault : null;
  if (vaultScope && vault == null) return;

  void restore({bool verifyOnly = false, bool recoverDeleted = false}) =>
      importVaultBackup(
        context,
        openVault: vault,
        verifyOnly: verifyOnly,
        recoverDeleted: recoverDeleted,
      );

  showAppSheet(
    context: context,
    title: 'Vault backup',
    builder: (sheet) {
      final theme = sheet.theme;
      VoidCallback closing(void Function() action) => () {
        Navigator.pop(sheet);
        action();
      };
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 11,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 5),
              decoration: BoxDecoration(
                color: theme.accentSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 11,
                children: [
                  const IconWell(
                    icon: Icons.lock_outline,
                    size: 30,
                    radius: 10,
                  ),
                  Expanded(
                    child: Text(
                      vault == null
                          ? 'Save all ${app.vaultCount} vaults in one ZIP '
                                'protected by a generated password.'
                          : 'Save an encrypted .anon copy of ${vault.name}. '
                                'Use its vault passphrase to restore it.',
                      style: theme.ui(
                        size: 13,
                        weight: FontWeight.w400,
                        color: theme.muted,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.backup_outlined),
              label: Text(
                vault == null ? 'Back up all vaults' : 'Back up this vault',
              ),
              onPressed: closing(
                vault == null
                    ? () => _saveAllVaults(context)
                    : () => _saveVault(context, vault),
              ),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(
                vaultScope ? 'Restore from .anon' : 'Restore from backup',
              ),
              onPressed: closing(restore),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.verified_outlined),
              label: const Text('Verify backup'),
              onPressed: closing(() => restore(verifyOnly: true)),
            ),
            if (vault != null)
              TextButton(
                onPressed: closing(() => restore(recoverDeleted: true)),
                child: const Text('Recover deleted accounts'),
              ),
          ],
        ),
      );
    },
  );
}

Future<void> _saveAllVaults(BuildContext context) async {
  final app = AppScope.appOf(context);
  final password = await askCredential(
    context,
    title: 'Save your ZIP password',
    message:
        'Keep this generated password somewhere safe. You also need the '
        'passphrase for each vault you restore.',
    label: 'ZIP password',
    create: true,
    generatedOnly: true,
  );
  if (password == null || !context.mounted) return;
  await _save(
    context,
    () async => (
      bytes: await exportAllVaults(app, password),
      fileName: BackupFile.allVaultsFileName(DateTime.now()),
      done: 'Backup saved',
    ),
  );
}

Future<void> _saveVault(BuildContext context, VaultRecord record) =>
    _save(context, () async {
      final entry = (await AppScope.appOf(
        context,
      ).backupSnapshot(id: record.id)).single;
      return (
        bytes: utf8.encode(entry.blob),
        fileName: BackupFile.singleVaultFileName(entry.record.name),
        done: 'Backup of ${entry.record.name} saved',
      );
    });

/// Builds a backup with [build], asks where to save it and reports the result.
Future<void> _save(
  BuildContext context,
  Future<({Uint8List bytes, String fileName, String done})> Function() build,
) async {
  String? done;
  await runAction(context, () async {
    final backup = await build();
    if (!context.mounted) return;
    final saved = await BackupFile.exportBytes(
      backup.bytes,
      fileName: backup.fileName,
    );
    if (saved) done = backup.done;
  }, failed: 'Could not save the backup');
  if (done != null && context.mounted) showAppToast(context, done!);
}

/// Picks a backup file and restores it. Inside [openVault] only a `.anon`
/// file is accepted and its accounts go into that vault. [verifyOnly] checks
/// the file and credentials without saving. [recoverDeleted] restores only
/// the accounts [openVault] had deleted.
Future<void> importVaultBackup(
  BuildContext context, {
  VaultRecord? openVault,
  bool verifyOnly = false,
  bool recoverDeleted = false,
}) async {
  final app = AppScope.appOf(context);
  final String error;
  try {
    final file = await BackupFile.pickForRestore(
      singleVaultOnly: openVault != null,
    );
    if (file == null || !context.mounted) return;
    var destination = openVault;
    if (file.isSingleVault &&
        !verifyOnly &&
        destination == null &&
        app.hasVaults) {
      final choice = await _chooseDestination(context, app.vaults);
      if (choice == null || !context.mounted) return;
      destination = choice.target;
    }

    final credential = await askCredential(
      context,
      title: file.isSingleVault ? 'Unlock saved vault' : 'Unlock ZIP backup',
      message: file.isSingleVault
          ? 'Use the vault passphrase in use when this file was saved.'
          : 'Use the ZIP password saved alongside this backup.',
      label: file.isSingleVault ? 'Vault passphrase' : 'ZIP password',
    );
    if (credential == null || !context.mounted) return;
    final result = await restoreBackup(
      app: app,
      bytes: file.bytes,
      credential: credential,
      isZip: !file.isSingleVault,
      prompts: VaultMergePrompts(context: context),
      stillRequested: () => context.mounted,
      destination: destination,
      openDestination: openVault != null,
      verifyOnly: verifyOnly,
      recoverDeleted: recoverDeleted,
      preview: (vaults) => _previewVaults(context, vaults, verifyOnly),
    );
    if (result.vaults == 0 || !context.mounted) return;
    final duplicates = result.duplicates;
    showAppToast(
      context,
      duplicates > 0
          ? '$duplicates duplicate ${duplicates == 1 ? 'entry' : 'entries'} kept in the destination'
          : verifyOnly
          ? 'Backup verified'
          : destination != null
          ? 'Accounts restored into ${destination.name}'
          : 'Restored ${countLabel(result.vaults, 'vault')}',
    );
    return;
  } on UnsupportedBackupFile {
    error = openVault == null
        ? 'Choose a .${BackupFile.singleVaultExtension} or .${BackupFile.allVaultsExtension} backup file.'
        : 'Choose a .${BackupFile.singleVaultExtension} file to restore into ${openVault.name}.';
  } on StaleVaultRevision {
    error =
        'Your vaults changed during the restore. Nothing was saved. Try again.';
  } on FormatException {
    error = 'Check the credential and backup size. Only backups created by this version are supported.';
  } catch (_) {
    error = 'Check that the file is available and try again.';
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Could not restore backup'),
      content: Text(error),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

Future<bool> _previewVaults(
  BuildContext context,
  List<VaultRecord> vaults,
  bool verifyOnly,
) async {
  if (!context.mounted) return false;
  final proceed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(verifyOnly ? 'Verify backup' : 'Restore vaults'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          for (final vault in vaults) Text(vault.name),
          const Text('You may need each vault’s passphrase.'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Continue'),
        ),
      ],
    ),
  );
  return proceed == true;
}

Future<({VaultRecord? target})?> _chooseDestination(
  BuildContext context,
  List<VaultRecord> vaults,
) => showDialog<({VaultRecord? target})>(
  context: context,
  builder: (ctx) => SimpleDialog(
    title: const Text('Restore into which vault?'),
    children: [
      for (final vault in vaults)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, (target: vault)),
          child: Text(vault.name),
        ),
      SimpleDialogOption(
        onPressed: () => Navigator.pop(ctx, (target: null)),
        child: const Text('Restore as a new vault'),
      ),
    ],
  ),
);
