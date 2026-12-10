import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../features/accounts/application/account_actions.dart';
import '../features/backup/application/backup.dart';
import '../features/backup/application/restore.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/unlock/application/passphrase_actions.dart';
import '../features/unlock/data/secure_key_store.dart';
import '../features/vault/application/session_controller.dart';
import '../features/vault/application/vault_actions.dart';
import '../features/vault/data/vault_storage.dart';
import '../features/vault/data/vault_store.dart';
import '../features/vault/domain/vault.dart';
import '../features/vault/domain/vault_data.dart';

/// The app's state for the UI: whether it is unlocked, its vaults and the
/// settings. [session], [passphrase], [vaultActions], [accountActions],
/// [backups] and [restores] make the changes. Every change goes through
/// the store's one queue and is saved as one revision.
class AppController extends ChangeNotifier {
  AppController({
    VaultRepository repository = const VaultRepository(),
    this.keys = const SecureKeyStore(),
    this.newId = newVaultId,
    this.now = DateTime.now,
  }) : store = VaultStore(repository: repository) {
    session = SessionController(store, keys, _changed, now);
    passphrase = PassphraseActions(store, session, keys, _changed, now, newId);
    vaultActions = VaultActions(session, now, newId);
    accountActions = AccountActions(session, now);
    backups = BackupActions(session, now);
    restores = RestoreActions(store, session, now, newId);
  }

  final VaultStore store;
  final SecureKeyStore keys;
  final String Function() newId;
  final DateTime Function() now;
  late final SessionController session;
  late final PassphraseActions passphrase;
  late final VaultActions vaultActions;
  late final AccountActions accountActions;
  late final BackupActions backups;
  late final RestoreActions restores;
  bool _disposed = false;

  /// Whether the passphrase is set. Until then the app shows first run.
  bool get hasPassphrase => store.hasData;
  bool get isUnlocked => session.current != null;

  /// Every vault while the app is unlocked, or none while it is locked.
  VaultData get data => session.data ?? VaultData.empty;

  /// The vaults in use.
  List<Vault> get vaults => data.active;
  List<Vault> get archivedVaults => data.archived;

  /// What vault [id] holds, or nothing when it is unknown or the app is
  /// locked.
  VaultContents contentsOf(String? id) =>
      (id == null ? null : data.byId(id)?.contents) ?? emptyContents;

  bool get biometricEnabled => store.lock.biometric;
  AppSettings get settings => store.settings;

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
    await store.commit(settings: next);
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
