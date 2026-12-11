import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../models/app_error.dart';
import 'vault_revision.dart';

/// Keeps the revision in one JSON file, plus a second copy of it. A write
/// goes to a temporary file that replaces the old one, under a file lock
/// shared by every window, and then to the copy the same way. When one
/// file can't be read, the other is used.
class VaultRepository {
  const VaultRepository({Directory? directory})
    : _overrideDirectory = directory;
  final Directory? _overrideDirectory;
  static Future<void> _pending = Future.value();

  static const _main = 'vaults.json';
  static const _copy = 'vaults.copy.json';

  Future<Directory> _directory() async =>
      (_overrideDirectory ??
              Directory(
                '${(await getApplicationSupportDirectory()).path}/bitanon',
              ))
          .create(recursive: true);

  /// The stored revision: the main file, or the copy when the main file is
  /// missing or can't be read. Empty when neither exists. Throws
  /// [AppError.storageDamaged] when neither can be read, and
  /// [AppError.newerVersion] at the first file a later version saved,
  /// without trying the other, so an older copy never stands in for it.
  Future<VaultRevision> _read(Directory directory) async {
    var found = false;
    for (final name in const [_main, _copy]) {
      final file = File('${directory.path}/$name');
      if (!await file.exists()) continue;
      found = true;
      try {
        return VaultRevision.decode(utf8.decode(await file.readAsBytes()));
      } on AppError catch (error) {
        if (identical(error, AppError.newerVersion)) rethrow;
        // Damaged: try the other file.
      } on FormatException {
        // Not UTF-8: try the other file.
      }
    }
    if (found) throw AppError.storageDamaged;
    return VaultRevision.empty;
  }

  Future<VaultRevision> load() => _guard(() async => _read(await _directory()));

  /// Throws [AppError.staleRevision] unless [next] follows the stored one.
  Future<void> save(VaultRevision next) => _serial(() => _save(next));

  /// Moves the stored files aside, keeping them under new names, so the app
  /// starts over empty. For files that [load] can't read.
  Future<void> setAside() => _serial(() async {
    final directory = await _directory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    for (final name in const [_main, _copy]) {
      final file = File('${directory.path}/$name');
      if (await file.exists()) {
        await file.rename('${directory.path}/unreadable-$stamp-$name');
      }
    }
  });

  Future<void> _save(VaultRevision next) async {
    final directory = await _directory();
    final lock = await File(
      '${directory.path}/vaults.lock',
    ).open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.blockingExclusive);
      if ((await _read(directory)).number != next.number - 1) {
        throw AppError.staleRevision;
      }
      final text = next.encode();
      for (final name in const [_main, _copy]) {
        final pending = File('${directory.path}/$name.pending');
        await pending.writeAsString(text, flush: true);
        await pending.rename('${directory.path}/$name');
      }
    } finally {
      await lock.close();
    }
  }

  static Future<void> _serial(Future<void> Function() action) {
    final result = _pending.then((_) => _guard(action));
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FileSystemException {
      throw AppError.storageUnavailable;
    }
  }
}
