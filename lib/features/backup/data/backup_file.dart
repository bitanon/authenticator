import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

import '../../../shared/errors.dart';
import '../../../shared/read_picked.dart';
import '../../vault/data/vault_crypto.dart';
import '../../vault/domain/vault.dart';
import 'save_options.dart' if (dart.library.js_interop) 'save_options_web.dart';

/// Saving and picking `.anon` backup files. A backup holds every vault in
/// use, sealed under the envelope ID [allVaultsId].
abstract final class BackupFile {
  static const extension = 'anon';

  static String nameFor(DateTime timestamp) {
    final seconds =
        timestamp.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond;
    return 'bitanon-all-${seconds.toRadixString(16)}.$extension';
  }

  /// Asks where to save [text]. Returns false when the user cancels. A
  /// browser that downloads instead can't cancel, so it returns true.
  static Future<bool> save(String text, {required String fileName}) async {
    final bytes = utf8.encode(text);
    if (bytes.length > VaultCrypto.maxBundleLength) throw AppError.tooLarge;
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Save encrypted backup',
      fileName: fileName,
      webOptions: saveOptions,
      mimeType: 'application/octet-stream',
      bytes: bytes,
    );
    return uri != null || savesByDownload;
  }

  /// Lets the user choose a backup. Returns its text, or null when nothing
  /// was chosen. Throws [AppError.unsupportedFile] for any other file, before
  /// its password is asked for.
  static Future<String?> pick() async {
    // Android and Apple pickers resolve extensions through system file types,
    // and file providers can omit the type for .anon, so the name is checked
    // after picking.
    final filterByExtension =
        kIsWeb ||
        switch (defaultTargetPlatform) {
          TargetPlatform.android ||
          TargetPlatform.iOS ||
          TargetPlatform.macOS => false,
          _ => true,
        };
    final file = await FilePicker.pickFile(
      dialogTitle: 'Choose a backup to restore',
      type: filterByExtension ? FileType.custom : FileType.any,
      allowedExtensions: filterByExtension ? const [extension] : null,
    );
    if (file == null) return null;
    if (file.extension?.toLowerCase() != extension) {
      throw AppError.unsupportedFile;
    }
    final text = (await readPickedText(
      file,
      VaultCrypto.maxBundleLength,
    )).trim();
    if (VaultCrypto.envelopeId(text) != allVaultsId) {
      throw AppError.unsupportedFile;
    }
    return text;
  }
}
