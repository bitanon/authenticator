import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:hashlib/codecs.dart' show toBase58;

import '../../../shared/errors.dart';
import '../../vault/data/vault_crypto.dart';
import '../../vault/domain/vault.dart';
import 'save_options.dart' if (dart.library.js_interop) 'save_options_web.dart';

/// Saving and picking `.anon` backup files. A file holds one vault's own
/// envelope, or a full backup whose envelope ID is [allVaultsId].
abstract final class BackupFile {
  static const extension = 'anon';

  static String vaultFileName(String vaultName) {
    final encoded = toBase58(utf8.encode(vaultName));
    final prefix = encoded.length > 12 ? encoded.substring(0, 12) : encoded;
    return 'bitanon-$prefix.$extension';
  }

  static String bundleFileName(DateTime timestamp) {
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

  /// Lets the user choose a backup. Returns its text, the ID it is sealed
  /// under (its vault's, for a single vault) and whether it is a full
  /// backup, or null when nothing was chosen.
  static Future<({String text, String id, bool isBundle})?> pick() async {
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
    const max = VaultCrypto.maxBundleLength;
    final size = await file.length();
    if (size != null && size > max) throw AppError.tooLarge;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in file.readAsByteStream()) {
      if (chunk.length > max - builder.length) throw AppError.tooLarge;
      builder.add(chunk);
    }
    final String text;
    try {
      text = utf8.decode(builder.takeBytes()).trim();
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    final id = VaultCrypto.envelopeId(text);
    return (text: text, id: id, isBundle: id == allVaultsId);
  }
}
