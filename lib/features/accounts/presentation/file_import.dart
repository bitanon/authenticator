import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/errors.dart';
import '../../../shared/overlays.dart';
import '../../unlock/presentation/credential_prompt.dart';
import '../domain/import/account_file.dart';
import 'review_list.dart';

/// Lets the user choose an export from another app, asks for its password
/// when it is encrypted, and opens the review list.
Future<void> importAccountFile(BuildContext context) async {
  final shell = AppScope.shellOf(context);
  String? text;
  await runAction(context, () async => text = await _pick());
  final chosen = text;
  if (chosen == null || !context.mounted) return;
  AccountFile? file;
  await runAction(context, () async {
    try {
      file = await parseAccountFile(chosen);
    } on AppError catch (error) {
      if (!identical(error, AppError.needsPassword) || !context.mounted) {
        rethrow;
      }
      await askPassphrase(
        context,
        title: 'Open the encrypted file',
        message: 'Enter the password you chose when you exported it.',
        label: 'File password',
        action: 'Open',
        icon: AppIcon.unlocked,
        onSubmit: (password) async =>
            file = await parseAccountFile(chosen, password: password),
      );
    }
  });
  final opened = file;
  if (opened == null) return;
  shell.open(
    reviewPage(
      opened.accounts,
      source: 'From a file',
      skipped: opened.skipped,
      plainFile: !opened.encrypted,
    ),
  );
}

/// The chosen file's text, or null when nothing was chosen.
Future<String?> _pick() async {
  final file = await FilePicker.pickFile(
    dialogTitle: 'Choose an export file',
    type: FileType.any,
  );
  if (file == null) return null;
  try {
    final size = await file.length();
    if (size != null && size > maxAccountFileLength) throw AppError.tooLarge;
    final bytes = await file.readAsBytes();
    if (bytes.length > maxAccountFileLength) throw AppError.tooLarge;
    return utf8.decode(bytes);
  } on FormatException {
    throw AppError.unsupportedFile;
  } finally {
    await clearPickedCopies();
  }
}

/// Removes the copies the file picker keeps in the app's cache on mobile,
/// since an export file can hold setup keys in the clear.
Future<void> clearPickedCopies() async {
  try {
    await FilePicker.clearTemporaryFiles();
  } catch (_) {
    // Platforms without a cache copy don't support this.
  }
}
