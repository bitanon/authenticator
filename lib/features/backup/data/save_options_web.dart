import 'package:file_picker_web/file_picker_web.dart';

FilePickerWebOptions get saveOptions => FilePickerWebOptions(
  saveMode: supportsShowSaveFileDialog
      ? WebSaveFileMode.dialog
      : WebSaveFileMode.download,
);

/// Whether saving starts a download that reports nothing back. Browsers
/// without a save dialog download the file, so no result means it started,
/// not that the user cancelled.
bool get savesByDownload => !supportsShowSaveFileDialog;
