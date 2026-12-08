import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import 'save_options.dart' if (dart.library.js_interop) 'save_options_web.dart';

abstract final class BackupFile {
  static const fileName = 'bitanon-vault.enc';

  static Future<bool> exportBlob(String blob) async {
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Save encrypted vault',
      fileName: fileName,
      webOptions: saveOptions,
      bytes: utf8.encode(blob),
    );
    return uri != null;
  }

  static Future<String?> importBlob() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Choose an encrypted vault',
    );
    return file == null ? null : utf8.decode(await file.readAsBytes());
  }
}
