import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:hashlib/codecs.dart' show toBase58;

import 'save_options.dart' if (dart.library.js_interop) 'save_options_web.dart';

class UnsupportedBackupFile implements Exception {
  const UnsupportedBackupFile();
}

abstract final class BackupFile {
  static const singleVaultExtension = 'anon';
  static const allVaultsExtension = 'zip';
  static const maxVaultBytes = 8 * 1024 * 1024;
  static const maxZipBytes = 64 * 1024 * 1024;
  static const _extensions = [singleVaultExtension, allVaultsExtension];

  static String singleVaultFileName(String vaultName) {
    final encoded = toBase58(utf8.encode(vaultName));
    final prefix = encoded.length > 12 ? encoded.substring(0, 12) : encoded;
    return 'bitanon-$prefix.$singleVaultExtension';
  }

  static String allVaultsFileName(DateTime timestamp) {
    final seconds =
        timestamp.millisecondsSinceEpoch ~/ Duration.millisecondsPerSecond;
    return 'bitanon-${seconds.toRadixString(16)}.$allVaultsExtension';
  }

  static Future<bool> exportBytes(
    Uint8List bytes, {
    required String fileName,
  }) async {
    final isZip = fileName.endsWith('.$allVaultsExtension');
    if (bytes.length > (isZip ? maxZipBytes : maxVaultBytes)) {
      throw const FormatException('Backup is too large');
    }
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Save encrypted backup',
      fileName: fileName,
      webOptions: saveOptions,
      mimeType: isZip ? 'application/zip' : 'application/octet-stream',
      bytes: bytes,
    );
    return uri != null;
  }

  static Future<({Uint8List bytes, bool isSingleVault})?> pickForRestore({
    bool singleVaultOnly = false,
  }) async {
    final extensions = singleVaultOnly
        ? const [singleVaultExtension]
        : _extensions;
    // Android and Apple pickers resolve extensions through system file types.
    // File providers can omit the type for .anon, so check the name after picking.
    final filterByExtension =
        kIsWeb ||
        switch (defaultTargetPlatform) {
          TargetPlatform.android ||
          TargetPlatform.iOS ||
          TargetPlatform.macOS => false,
          _ => true,
        };
    final file = await FilePicker.pickFile(
      dialogTitle: singleVaultOnly
          ? 'Choose a .anon vault backup'
          : 'Choose a backup to restore',
      type: filterByExtension ? FileType.custom : FileType.any,
      allowedExtensions: filterByExtension ? extensions : null,
    );
    if (file == null) return null;
    final extension = file.extension?.toLowerCase();
    if (!extensions.contains(extension)) {
      throw const UnsupportedBackupFile();
    }
    final isSingleVault = extension == singleVaultExtension;
    final max = isSingleVault ? maxVaultBytes : maxZipBytes;
    final size = await file.length();
    if (size != null && size > max) {
      throw const FormatException('Backup is too large');
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in file.readAsByteStream()) {
      if (chunk.length > max - builder.length) {
        throw const FormatException('Backup is too large');
      }
      builder.add(chunk);
    }
    return (bytes: builder.takeBytes(), isSingleVault: isSingleVault);
  }
}
