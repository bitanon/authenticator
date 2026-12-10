import '../../models/app_error.dart';
import '../../models/app_settings.dart';
import '../../models/backup_marks.dart';
import '../../models/lock_state.dart';
import 'vault_revision.dart';

/// What the app stores: the latest revision, and one queue that saves each
/// change as the next revision, so every change sees the one before it.
class VaultStore {
  VaultStore({this.repository = const VaultRepository()});

  final VaultRepository repository;

  /// Called after another window's save made this store reload. The open
  /// vaults may be out of date then.
  void Function()? onReload;

  VaultRevision _revision = VaultRevision.empty;
  Future<void> _pending = Future.value();

  VaultRevision get revision => _revision;
  AppSettings get settings => _revision.settings;
  LockState get lock => _revision.lock;
  BackupMarks get backup => _revision.backup;

  /// Every vault, sealed, or null until the passphrase is set.
  String? get data => _revision.data;

  /// Whether the passphrase is set, so there are vaults to unlock.
  bool get hasData => data != null;

  Future<void> load() async => _revision = await repository.load();

  /// Runs [action] after every change queued before it. An action must not
  /// queue another one, or both wait forever.
  Future<T> queue<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  /// Saves the next revision with the given parts replaced. Call it inside
  /// [queue]. When another window saved first, reloads, calls [onReload]
  /// and throws [AppError.staleRevision].
  Future<void> commit({
    AppSettings? settings,
    LockState? lock,
    BackupMarks? backup,
    String? data,
  }) async {
    final next = _revision.next(
      settings: settings,
      lock: lock,
      backup: backup,
      data: data,
    );
    try {
      await repository.save(next);
    } on AppError catch (error) {
      if (identical(error, AppError.staleRevision)) {
        try {
          await load();
        } finally {
          // Lock even when the reload fails, since the open vaults are stale.
          onReload?.call();
        }
      }
      rethrow;
    }
    _revision = next;
  }
}
