import 'dart:io';
import 'dart:typed_data';

import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/logic/state/app_controller.dart';
import 'package:authenticator/models/account.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/models/vault_data.dart';
import 'package:authenticator/models/vault_record.dart';
import 'package:authenticator/vault/storage/secure_key_store.dart';
import 'package:authenticator/vault/storage/vault_revision.dart';

const passphrase = 'Correct horse 1!';
const otherPassphrase = 'Battery staple 2?';

/// The cached key kept in memory instead of the system keystore.
class MemoryKeyStore implements SecureKeyStore {
  Uint8List? key;

  /// Makes every read fail, like a cancelled biometric check.
  bool failReads = false;

  /// Makes turning biometric unlock on fail, like a cancelled check.
  bool failChecks = false;

  /// Makes saving a key fail, like a check cancelled on Android.
  bool failSaves = false;

  /// How many biometric checks turning it on asked for.
  int checks = 0;

  /// How many times the cached key was read, each one a biometric check.
  int reads = 0;

  /// Whether the platform can keep a key behind biometrics. Off by default,
  /// as on the desktop the widget tests run on.
  @override
  bool supportsBiometric = false;

  /// Whether the device has biometrics set up.
  bool hasBiometrics = true;

  @override
  Future<bool> biometricAvailable() async => supportsBiometric && hasBiometrics;

  @override
  Future<void> enroll(Uint8List key) async {
    checks++;
    if (failChecks) throw AppError.biometricCheckFailed;
    await saveKey(key);
  }

  @override
  Future<void> saveKey(Uint8List key) async {
    if (failSaves) throw StateError('Biometric check cancelled');
    this.key = Uint8List.fromList(key);
  }

  @override
  Future<Uint8List?> readKey() async {
    reads++;
    if (failReads) throw StateError('Biometric check cancelled');
    final cached = key;
    return cached == null ? null : Uint8List.fromList(cached);
  }

  @override
  Future<void> clear() async => key = null;
}

/// A clock that only moves when a test moves it.
class FakeClock {
  DateTime time = DateTime(2026, 3, 1, 9);

  DateTime now() => time;

  void advance(Duration duration) => time = time.add(duration);
}

/// Backup files kept in memory instead of saved through a dialog.
class MemorySaver {
  /// The saved files' text, by file name.
  final files = <String, String>{};

  /// Makes every save cancelled, as when the user closes the dialog.
  bool cancel = false;

  /// Runs while the dialog shows, as when the app leaves the screen.
  void Function()? onSave;

  Future<bool> save(String text, {required String fileName}) async {
    onSave?.call();
    if (cancel) return false;
    files[fileName] = text;
    return true;
  }
}

/// An app on its own temporary folder, as on a fresh device.
class Harness {
  Harness._(this.directory, this.keys, this.clock, this.saver, this.app);

  final Directory directory;
  final MemoryKeyStore keys;
  final FakeClock clock;
  final MemorySaver saver;
  final AppController app;

  static Future<Harness> create() async {
    final directory = await Directory.systemTemp.createTemp('bitanon-test-');
    final keys = MemoryKeyStore();
    final clock = FakeClock();
    final saver = MemorySaver();
    var ids = 0;
    final app = AppController(
      repository: VaultRepository(directory: directory),
      keys: keys,
      now: clock.now,
      newId: () => 'vault-${++ids}',
      saveBackupFile: saver.save,
    );
    await app.init();
    return Harness._(directory, keys, clock, saver, app);
  }

  /// A second app on the same folder, like another window.
  Future<AppController> secondWindow() async {
    var ids = 0;
    final other = AppController(
      repository: VaultRepository(directory: directory),
      keys: keys,
      now: clock.now,
      newId: () => 'window-${++ids}',
    );
    await other.init();
    return other;
  }

  /// Sets the passphrase, which unlocks the app with one vault, Personal,
  /// and returns that vault's ID.
  Future<String> setUp() async {
    await app.passphrase.setUp(passphrase);
    return app.vaults.single.id;
  }

  /// Adds a vault called [name], setting the passphrase first if it isn't
  /// set yet, and returns its ID.
  Future<String> createVault(String name) async {
    if (!app.hasPassphrase) await setUp();
    return app.vaultActions.create(name);
  }

  /// The accounts of vault [id].
  List<Account> accountsOf(String id) => app.contentsOf(id).accounts;

  Future<void> dispose() async {
    app.dispose();
    await directory.delete(recursive: true);
  }
}

const _base32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

/// A vault with ID [id], called [name] or its ID, holding what it is
/// given.
Vault testVault(
  String id, {
  String? name,
  DateTime? createdAt,
  DateTime? archivedAt,
  int? color,
  List<Account> accounts = const [],
  Set<String> deleted = const {},
  List<ArchivedAccount> archivedAccounts = const [],
}) => Vault(
  VaultRecord(
    id: id,
    name: name ?? id,
    createdAt: createdAt ?? DateTime.utc(2026),
    archivedAt: archivedAt,
    color: color,
  ),
  (accounts: accounts, deleted: deleted, archived: archivedAccounts),
);

/// Account [n], with a secret of its own. [n] is below 1024.
Account testAccount(int n, {OtpKind kind = OtpKind.totp}) =>
    OtpAuth.createAccount(
      kind: kind,
      issuer: 'Issuer $n',
      label: 'user$n@example.com',
      secret: 'JBSWY3DPEHPK3P${_base32[n ~/ 32]}${_base32[n % 32]}',
      qrContent: 'test-account-$n',
    );
