import 'dart:convert';
import 'dart:typed_data';

import 'package:authenticator/features/backup/data/backup_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';

class _SavePicker extends FilePickerPlatform {
  Uri? result;
  late Uint8List received;
  late String suggestedName;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    received = bytes;
    suggestedName = fileName;
    return result;
  }
}

void main() {
  test('save picker receives encrypted bytes and handles content URIs and cancellation', () async {
    final previous = FilePickerPlatform.instance;
    addTearDown(() => FilePickerPlatform.instance = previous);
    final picker = _SavePicker();
    FilePickerPlatform.instance = picker;
    picker.result = Uri.parse('content://documents/selected-backup');
    expect(await BackupFile.exportBlob('encrypted payload'), isTrue);
    expect(utf8.decode(picker.received), 'encrypted payload');
    expect(picker.suggestedName, 'bitanon-vault.enc');
    picker.result = null;
    expect(await BackupFile.exportBlob('encrypted payload'), isFalse);
  });
}
