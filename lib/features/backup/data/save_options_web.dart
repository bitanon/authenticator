import 'package:file_picker_web/file_picker_web.dart';

FilePickerWebOptions get saveOptions => FilePickerWebOptions(
  saveMode: supportsShowSaveFileDialog
      ? WebSaveFileMode.dialog
      : WebSaveFileMode.download,
);
