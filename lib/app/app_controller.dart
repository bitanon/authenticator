import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../features/accounts/application/account_actions.dart';
import '../features/accounts/domain/account.dart';
import '../features/backup/application/backup.dart';
import '../features/backup/application/restore.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/unlock/data/secure_key_store.dart';
import '../features/vault/application/session_controller.dart';
import '../features/vault/application/vault_actions.dart';
import '../features/vault/data/vault_codec.dart';
import '../features/vault/data/vault_storage.dart';
import '../features/vault/data/vault_store.dart';
import '../features/vault/domain/vault.dart';

/// The app's state for the UI: the vaults, the open vault and the settings.
/// [session], [vaultActions], [accountActions], [backups] and [restores]
/// make the changes. Every change goes through the store's one queue and is
/// saved as one revision.
class AppController extends ChangeNotifier {
  AppController({
    VaultRepository repository = const VaultRepository(),
    this.keys = const SecureKeyStore(),
    this.newId = newVaultId,
    this.now = DateTime.now,
  }) : store = VaultStore(repository: repository) {
    session = SessionController(store, keys, _changed, now);
    vaultActions = VaultActions(store, session, keys, _changed, now, newId);
    accountActions = AccountActions(store, session, _changed, now);
    backups = BackupActions(store, session, _changed, now);
    restores = RestoreActions(store, session, _changed, now, newId);
  }

  final VaultStore store;
  final SecureKeyStore keys;
  final String Function() newId;
  final DateTime Function() now;
  late final SessionController session;
  late final VaultActions vaultActions;
  late final AccountActions accountActions;
  late final BackupActions backups;
  late final RestoreActions restores;
  bool _disposed = false;

  /// The vaults in use.
  List<VaultRecord> get vaults => store.catalog.activeVaults;
  List<VaultRecord> get archivedVaults => [
    for (final vault in store.records)
      if (vault.isArchived) vault,
  ];
  bool get hasVaults => vaults.isNotEmpty;
  VaultRecord? vaultById(String id) => store.record(id);

  /// The vault opened last.
  String? get activeId => store.catalog.activeId;
  VaultRecord? get activeVault => switch (activeId) {
    final id? => store.record(id),
    null => null,
  };

  /// The open vault's ID, or null while every vault is locked.
  String? get openId => session.current?.id;
  bool get isUnlocked => session.current != null;
  List<Account> get accounts => session.current?.accounts ?? const [];
  List<TrashedAccount> get trash => session.current?.trash ?? const [];
  bool get biometricEnabled => session.record?.biometric ?? false;
  AppSettings get settings => store.catalog.settings;

  Future<void> init() async {
    await store.load();
    _changed();
  }

  /// Keeps stored vaults that can't be read under a new name and starts
  /// over empty, so they can be restored from a backup.
  Future<void> setAsideStorage() async {
    await store.repository.setAside();
    await init();
  }

  Future<void> updateSettings(AppSettings next) => store.queue(() async {
    await store.commitCatalog(store.catalog.copyWith(settings: next));
    session.autoLock.touch();
    _changed();
  });

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    session.dispose();
    super.dispose();
  }
}
