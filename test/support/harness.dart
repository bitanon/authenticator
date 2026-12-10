import 'dart:io';
import 'dart:typed_data';

import 'package:authenticator/app/app_controller.dart';
import 'package:authenticator/features/accounts/domain/account.dart';
import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/features/unlock/data/secure_key_store.dart';
import 'package:authenticator/features/vault/data/vault_storage.dart';
import 'package:authenticator/shared/errors.dart';

const passphrase = 'Correct horse 1!';
const otherPassphrase = 'Battery staple 2?';

/// Cached keys kept in memory instead of the system keystore.
class MemoryKeyStore implements SecureKeyStore {
  final keys = <String, Uint8List>{};

  /// Makes every read fail, like a cancelled biometric check.
  bool failReads = false;

  /// Makes turning biometric unlock on fail, like a cancelled check.
  bool failChecks = false;

  /// Makes saving a key fail, like a check cancelled on Android.
  bool failSaves = false;

  /// How many biometric checks turning it on asked for.
  int checks = 0;

  @override
  Future<void> enroll(String id, Uint8List key) async {
    checks++;
    if (failChecks) throw AppError.biometricCheckFailed;
    await saveKey(id, key);
  }

  @override
  Future<void> saveKey(String id, Uint8List key) async {
    if (failSaves) throw StateError('Biometric check cancelled');
    keys[id] = Uint8List.fromList(key);
  }

  @override
  Future<Uint8List?> readKey(String id) async {
    if (failReads) throw StateError('Biometric check cancelled');
    final key = keys[id];
    return key == null ? null : Uint8List.fromList(key);
  }

  @override
  Future<void> clear(String id) async => keys.remove(id);
}

/// A clock that only moves when a test moves it.
class FakeClock {
  DateTime time = DateTime(2026, 3, 1, 9);

  DateTime now() => time;

  void advance(Duration duration) => time = time.add(duration);
}

/// An app on its own temporary folder, as on a fresh device.
class Harness {
  Harness._(this.directory, this.keys, this.clock, this.app);

  final Directory directory;
  final MemoryKeyStore keys;
  final FakeClock clock;
  final AppController app;

  static Future<Harness> create() async {
    final directory = await Directory.systemTemp.createTemp('bitanon-test-');
    final keys = MemoryKeyStore();
    final clock = FakeClock();
    var ids = 0;
    final app = AppController(
      repository: VaultRepository(directory: directory),
      keys: keys,
      now: clock.now,
      newId: () => 'vault-${++ids}',
    );
    await app.init();
    return Harness._(directory, keys, clock, app);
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

  /// Creates a vault, which opens it, and returns its ID.
  Future<String> createVault(String name, {String secret = passphrase}) async {
    await app.vaultActions.create(name, secret);
    return app.openId!;
  }

  Future<void> dispose() async {
    app.dispose();
    await directory.delete(recursive: true);
  }
}

const _base32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

/// Account [n], with a secret of its own. [n] is below 1024.
Account testAccount(int n, {OtpKind kind = OtpKind.totp}) =>
    OtpAuth.createAccount(
      kind: kind,
      issuer: 'Issuer $n',
      label: 'user$n@example.com',
      secret: 'JBSWY3DPEHPK3P${_base32[n ~/ 32]}${_base32[n % 32]}',
      qrContent: 'test-account-$n',
    );
