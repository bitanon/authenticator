import '../../../shared/errors.dart';
import '../domain/vault.dart';
import 'vault_storage.dart';

/// The stored vaults: the latest revision, and one queue that saves each
/// change as the next revision, so every change sees the one before it.
class VaultStore {
  VaultStore({this.repository = const VaultRepository()});

  final VaultRepository repository;

  /// Called after another window's save made this store reload. An open
  /// vault's contents may be out of date then.
  void Function()? onReload;

  VaultRevision _revision = VaultRevision.empty;
  Future<void> _pending = Future.value();

  VaultRevision get revision => _revision;
  CatalogState get catalog => _revision.catalog;
  Map<String, String> get blobs => _revision.blobs;

  /// Every vault record, those in Archived vaults included.
  List<VaultRecord> get records => catalog.vaults;

  VaultRecord? record(String id) =>
      records.where((vault) => vault.id == id).firstOrNull;

  /// The record of vault [id] while it is in use. Throws
  /// [AppError.staleRevision] when it is gone or in Archived vaults.
  VaultRecord activeRecord(String id) => switch (record(id)) {
    final vault? when !vault.isArchived => vault,
    _ => throw AppError.staleRevision,
  };

  /// The sealed data of vault [id]. Throws [AppError.staleRevision] when the
  /// vault is gone.
  String blob(String id) => blobs[id] ?? (throw AppError.staleRevision);

  Future<void> load() async => _revision = await repository.load();

  /// Runs [action] after every change queued before it. An action must not
  /// queue another one, or both wait forever.
  Future<T> queue<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  /// Saves [catalog] and [blobs] as the next revision. Call it inside
  /// [queue]. When another window saved first, reloads, calls [onReload]
  /// and throws [AppError.staleRevision].
  Future<void> commit(CatalogState catalog, Map<String, String> blobs) async {
    final next = VaultRevision(
      _revision.number + 1,
      catalog,
      Map.unmodifiable(blobs),
    );
    try {
      await repository.save(next);
    } on AppError catch (error) {
      if (identical(error, AppError.staleRevision)) {
        try {
          await load();
        } finally {
          // Lock even when the reload fails, since the open vault is stale.
          onReload?.call();
        }
      }
      rethrow;
    }
    _revision = next;
  }

  /// Saves a catalog change alone.
  Future<void> commitCatalog(CatalogState catalog) => commit(catalog, blobs);
}
