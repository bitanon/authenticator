import 'dart:async';
import 'dart:js_interop';

import '../../models/app_error.dart';
import 'vault_revision.dart';

@JS('indexedDB.open')
external _Request _open(String name, int version);

@JS('navigator.storage')
external _StorageManager? get _storageManager;

extension type _StorageManager(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> persisted();
  external JSPromise<JSBoolean> persist();
}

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
  external _Request delete(String key);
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

  /// Throws [AppError.storageDamaged] when the stored revision can't be
  /// read, and [AppError.newerVersion] when a later version saved it.
  Future<VaultRevision> load() => _transact(null);

  /// Throws [AppError.staleRevision] unless [next] follows the stored one.
  Future<void> save(VaultRevision next) async {
    await _transact(next);
    _keepStorage();
  }

  static var _askedToKeep = false;

  /// Asks the browser once per visit to keep this site's storage, so it
  /// isn't cleared to make room or after weeks without a visit. Browsers
  /// may grant it silently, ask the user or decline.
  static void _keepStorage() {
    final manager = _storageManager;
    if (_askedToKeep || manager == null) return;
    _askedToKeep = true;
    unawaited(() async {
      try {
        if (!(await manager.persisted().toDart).toDart) {
          await manager.persist().toDart;
        }
      } catch (_) {
        // Not offered here. The backup reminder still applies.
      }
    }());
  }

  /// Moves the stored revision aside, keeping it under a new key, so the
  /// app starts over empty. For a revision that [load] can't read.
  Future<void> setAside() async {
    final database = await _database();
    try {
      final txn = database.transaction(_store, 'readwrite');
      final store = txn.objectStore(_store);
      final request = store.get('revision');
      final done = Completer<void>();
      txn.oncomplete = (() => done.complete()).toJS;
      txn.onabort = (() => done.completeError(
        AppError.storageUnavailable,
      )).toJS;
      request.onsuccess = (() {
        final stored = request.result;
        if (stored == null) return;
        final stamp = DateTime.now().millisecondsSinceEpoch;
        store
          ..put((stored as JSString).toDart, 'unreadable-$stamp')
          ..delete('revision');
      }).toJS;
      await done.future;
    } finally {
      database.close();
    }
  }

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
            try {
              current = VaultRevision.decode((stored as JSString).toDart);
            } on AppError catch (error) {
              // A later version's revision stays as it is, never set aside.
              if (identical(error, AppError.newerVersion)) rethrow;
              throw AppError.storageDamaged;
            }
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
