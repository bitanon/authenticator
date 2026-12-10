import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../models/app_error.dart';

/// The text of a picked [file], read as UTF-8. Reading stops as soon as it
/// passes [max] bytes, even when the platform can't tell the size first.
/// Throws [AppError.tooLarge] past [max] and [AppError.unsupportedFile] for
/// text that isn't UTF-8.
Future<String> readPickedText(PlatformFile file, int max) async {
  final size = await file.length();
  if (size != null && size > max) throw AppError.tooLarge;
  final builder = BytesBuilder(copy: false);
  await for (final chunk in file.readAsByteStream()) {
    if (chunk.length > max - builder.length) throw AppError.tooLarge;
    builder.add(chunk);
  }
  try {
    return utf8.decode(builder.takeBytes());
  } on FormatException {
    throw AppError.unsupportedFile;
  }
}

/// Lets the user choose a file and returns its text, or null when nothing
/// was chosen. See [readPickedText] for [maxLength].
Future<String?> pickTextFile({
  required String title,
  required int maxLength,
}) async {
  final file = await FilePicker.pickFile(
    dialogTitle: title,
    type: FileType.any,
  );
  if (file == null) return null;
  try {
    return await readPickedText(file, maxLength);
  } finally {
    await clearPickedCopies();
  }
}

/// Lets the user choose an image and returns its path, or null when nothing
/// was chosen or the platform gives no path. Call [clearPickedCopies] once
/// the image is read.
Future<String?> pickImagePath({required String title}) async {
  final file = await FilePicker.pickFile(
    dialogTitle: title,
    type: FileType.image,
  );
  return file?.path;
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
