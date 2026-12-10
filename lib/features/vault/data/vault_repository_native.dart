import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../shared/errors.dart';
import 'vault_storage.dart';

/// Keeps the revision in one JSON file. A write goes to a temporary file
/// that replaces the old one, under a file lock shared by every window.
class VaultRepository {
  const VaultRepository({Directory? directory})
    : _overrideDirectory = directory;
  final Directory? _overrideDirectory;
  static Future<void> _pending = Future.value();

  Future<Directory> _directory() async =>
      (_overrideDirectory ??
              Directory(
                '${(await getApplicationSupportDirectory()).path}/bitanon',
              ))
          .create(recursive: true);

  Future<VaultRevision> _read(File state) async => await state.exists()
      ? VaultRevision.decode(await state.readAsString())
      : VaultRevision.empty;

  Future<VaultRevision> load() => _guard(() async {
    final directory = await _directory();
    return _read(File('${directory.path}/vaults.json'));
  });

  /// Throws [AppError.staleRevision] unless [next] follows the stored one.
  Future<void> save(VaultRevision next) {
    final result = _pending.then((_) => _guard(() => _save(next)));
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> _save(VaultRevision next) async {
    final directory = await _directory();
    final state = File('${directory.path}/vaults.json');
    final pending = File('${directory.path}/vaults.pending');
    final lock = await File(
      '${directory.path}/vaults.lock',
    ).open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.blockingExclusive);
      if ((await _read(state)).number != next.number - 1) {
        throw AppError.staleRevision;
      }
      await pending.writeAsString(next.encode(), flush: true);
      await pending.rename(state.path);
    } finally {
      await lock.close();
    }
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FileSystemException {
      throw AppError.storageUnavailable;
    }
  }
}
