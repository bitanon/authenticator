import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'vault_storage.dart';

class VaultRepository {
  const VaultRepository({Directory? directory})
    : _overrideDirectory = directory;
  final Directory? _overrideDirectory;
  static Future<void> _pending = Future.value();

  Future<Directory> _directory() async =>
      (_overrideDirectory ??
              Directory(
                '${(await getApplicationSupportDirectory()).path}/bitanon-v2',
              ))
          .create(recursive: true);

  Future<VaultRevision> _read(File state) async => await state.exists()
      ? VaultRevision.decode(await state.readAsString())
      : VaultRevision.empty;

  Future<VaultRevision> load() async {
    final directory = await _directory();
    return _read(File('${directory.path}/vaults.json'));
  }

  Future<void> save(VaultRevision next) {
    final result = _pending.then((_) => _save(next));
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> _save(VaultRevision next) async {
    final directory = await _directory();
    final state = File('${directory.path}/vaults.json');
    final pending = File('${directory.path}/vaults.pending');
    final lock = await File('${directory.path}/vaults.lock')
        .open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.blockingExclusive);
      if ((await _read(state)).number != next.number - 1) {
        throw const StaleVaultRevision();
      }
      await pending.writeAsString(next.encode(), flush: true);
      await pending.rename(state.path);
    } finally {
      await lock.close();
    }
  }
}
