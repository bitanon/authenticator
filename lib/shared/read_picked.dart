import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'errors.dart';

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
