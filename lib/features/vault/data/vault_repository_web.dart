import 'dart:async';
import 'dart:js_interop';

import '../../../shared/errors.dart';
import 'vault_storage.dart';

@JS('indexedDB.open')
external _Request _open(String name, int version);

extension type _Request(JSObject _) implements JSObject {
  external set onupgradeneeded(JSFunction callback);
  external set onsuccess(JSFunction callback);
  external set onerror(JSFunction callback);
  external JSAny? get result;
}

extension type _Database(JSObject _) implements JSObject {
  external void createObjectStore(String name);
  external _Transaction transaction(String name, String mode);
  external void close();
}

extension type _Transaction(JSObject _) implements JSObject {
  external _Store objectStore(String name);
  external set oncomplete(JSFunction callback);
  external set onabort(JSFunction callback);
  external void abort();
}

extension type _Store(JSObject _) implements JSObject {
  external _Request get(String key);
  external _Request put(String value, String key);
}

/// Keeps the revision in IndexedDB. One transaction reads the stored
/// revision and writes its direct successor.
class VaultRepository {
  const VaultRepository();
  static const _store = 'vaults';

  Future<_Database> _database() {
    final open = _open('bitanon', 1);
    final result = Completer<_Database>();
    open.onupgradeneeded = (() {
      _Database(open.result as JSObject).createObjectStore(_store);
    }).toJS;
    open.onsuccess = (() => result.complete(
      _Database(open.result as JSObject),
    )).toJS;
    open.onerror = (() => result.completeError(
      AppError.storageUnavailable,
    )).toJS;
    return result.future;
  }

  Future<VaultRevision> load() => _transact(null);

  /// Throws [AppError.staleRevision] unless [next] follows the stored one.
  Future<void> save(VaultRevision next) async => await _transact(next);

  Future<VaultRevision> _transact(VaultRevision? next) async {
    final database = await _database();
    try {
      final txn = database.transaction(
        _store,
        next == null ? 'readonly' : 'readwrite',
      );
      final store = txn.objectStore(_store);
      final request = store.get('revision');
      final result = Completer<VaultRevision>();
      var current = VaultRevision.empty;
      Object? failure;
      txn.oncomplete = (() => result.complete(next ?? current)).toJS;
      txn.onabort = (() => result.completeError(
        failure ?? AppError.storageUnavailable,
      )).toJS;
      request.onsuccess = (() {
        try {
          final stored = request.result;
          if (stored != null) {
            current = VaultRevision.decode((stored as JSString).toDart);
          }
          if (next != null) {
            if (current.number != next.number - 1) {
              throw AppError.staleRevision;
            }
            store.put(next.encode(), 'revision');
          }
        } catch (error) {
          failure = error;
          txn.abort();
        }
      }).toJS;
      return await result.future;
    } finally {
      database.close();
    }
  }
}
