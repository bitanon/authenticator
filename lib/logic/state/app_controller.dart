import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../../models/app_settings.dart';
import '../../models/vault_data.dart';
import '../../vault/actions/account_actions.dart';
import '../../vault/actions/backup_actions.dart';
import '../../vault/actions/passphrase_actions.dart';
import '../../vault/actions/restore_actions.dart';
import '../../vault/actions/vault_actions.dart';
import '../../vault/rules/vault_rules.dart';
import '../../vault/session/access_check.dart';
import '../../vault/session/session_controller.dart';
import '../../vault/storage/backup_file.dart';
import '../../vault/storage/secure_key_store.dart';
import '../../vault/storage/vault_revision.dart';
import '../../vault/storage/vault_store.dart';

/// The app's state for the UI: whether it is unlocked, its vaults and the
/// settings. [session], [passphrase], [vaultActions], [accountActions],
/// [backups] and [restores] make the changes. Every change goes through
/// the store's one queue and is saved as one revision.
class AppController extends ChangeNotifier {
  AppController({
    VaultRepository repository = const VaultRepository(),
    SecureKeyStore keys = const SecureKeyStore(),
    this.newId = newVaultId,
    this.now = DateTime.now,
    SaveBackupFile saveBackupFile = BackupFile.save,
  }) : store = VaultStore(repository: repository) {
    session = SessionController(store, keys, _changed, now);
    passphrase = PassphraseActions(session, now, newId);
    vaultActions = VaultActions(session, now, newId);
    accountActions = AccountActions(session, now);
    backups = BackupActions(session, now, saveBackupFile);
    restores = RestoreActions(session, now, newId);
  }

  final VaultStore store;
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

  /// Whether accounts or the passphrase changed since the last backup, and
  /// since the reminder was last dismissed.
  bool get needsBackup => store.backup.needsBackup(data.changedAt);

  /// Whether restoring a backup is open: while unlocked, or on first run.
  bool get canRestore => isUnlocked || !hasPassphrase;

  /// Whether to remind the user to back up: something changed since the
  /// last backup and the reminder is on.
  bool get showBackupReminder => needsBackup && settings.backupReminder;

  bool get biometricEnabled => session.biometric.enabled;

  /// Whether this device can unlock with biometrics, so its switches show.
  bool get biometricSupported => session.biometric.keys.supportsBiometric;

  /// Whether a biometric check can stand in for the passphrase now.
  bool get biometricReady => biometricSupported && biometricEnabled;

  /// A check of access before a sensitive action, or null while locked.
  AccessCheck? checkAccess() => AccessCheck.of(session);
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
