import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/features/backup/application/restore_backup.dart';
import 'package:authenticator/features/unlock/data/secure_key_store.dart';
import 'package:authenticator/features/vault/application/app_controller.dart';
import 'package:authenticator/features/vault/data/vault_store.dart';

class _MemoryStore extends Fake implements VaultStore {
  String? blob;
  bool fail = false;
  @override
  Future<bool> exists() async => blob != null;
  @override
  Future<String?> readBlob() async => blob;
  @override
  Future<void> writeBlob(String value) async {
    if (fail) throw StateError('Storage unavailable');
    blob = value;
  }
}

class _MemoryKeys extends Fake implements SecureKeyStore {
  Uint8List? key;
  @override
  Future<void> saveKey(Uint8List value) async {
    key = value;
  }

  @override
  Future<Uint8List?> readKey() async => key;
}

void main() {
  Future<bool> unexpectedPreview(int total, int newKeys) =>
      fail('Unexpected import preview');
  late _MemoryStore store;
  late AppController vault;
  final first = OtpAuth.parse('otpauth://totp/First?secret=JBSWY3DPEHPK3PXP')!;
  final second = first.copyWith(id: 'second', issuer: 'Second');

  setUp(() async {
    store = _MemoryStore();
    vault = AppController(store: store, keys: _MemoryKeys());
    await vault.createVault('123456');
  });

  test('biometric session can save and export a PIN-readable vault', () async {
    await vault.setBiometricEnabled(true);
    vault.lock();
    expect(await vault.unlockWithCachedKey(), isTrue);
    await vault.addAccount(first);
    final backup = vault.exportEncrypted()!;
    vault.lock();
    expect(await vault.unlockWithPin('123456'), isTrue);
    expect(vault.accounts.single.id, first.id);
    expect(vault.decodeBackup(backup, pin: '123456')!.single.id, first.id);
  });

  test(
    'failed writes leave the last committed state and later saves succeed',
    () async {
      store.fail = true;
      await expectLater(vault.addAccount(first), throwsStateError);
      expect(vault.accounts, isEmpty);
      store.fail = false;
      await Future.wait([vault.addAccount(first), vault.addAccount(second)]);
      vault.lock();
      expect(await vault.unlockWithPin('123456'), isTrue);
      expect(vault.count, 2);
    },
  );

  test(
    'foreign vault requires its PIN and repeated restore skips duplicates',
    () async {
      final other = AppController(store: _MemoryStore(), keys: _MemoryKeys());
      await other.createVault('654321');
      await other.addAccount(first);
      Future<String?> pick() async => other.exportEncrypted();
      expect(
        await restoreBackup(vault, pick, () async => null, unexpectedPreview),
        isNull,
      );
      await expectLater(
        restoreBackup(vault, pick, () async => '000000', unexpectedPreview),
        throwsFormatException,
      );
      Future<int?> review(int expectedNew, bool approve) => restoreBackup(
        vault,
        pick,
        () async => '654321',
        (total, newKeys) async {
          expect(total, 1);
          expect(newKeys, expectedNew);
          return approve;
        },
      );
      expect(await review(1, false), isNull);
      expect(vault.count, 0);
      expect(await review(1, true), 1);
      expect(await review(0, false), isNull);
      expect(await vault.importAccounts([second, second]), 1);
    },
  );

  test('invalid and cancelled imports preserve existing accounts', () async {
    await vault.addAccount(first);
    await vault.addAccount(second);
    final saved = store.blob;
    Future<String?> pick() async => 'broken';
    await expectLater(
      restoreBackup(vault, pick, () async => '123456', unexpectedPreview),
      throwsFormatException,
    );
    expect(
      await restoreBackup(vault, pick, () async => null, unexpectedPreview),
      isNull,
    );
    expect(
      await restoreBackup(
        vault,
        () async => null,
        () => fail('Unexpected PIN prompt'),
        unexpectedPreview,
      ),
      isNull,
    );
    expect(vault.count, 2);
    expect(store.blob, saved);
  });

  test('setup URI preserves settings and escaped account labels', () {
    final account = first.copyWith(
      issuer: 'A & B',
      label: 'me+work@example.com',
    );
    final parsed = OtpAuth.parse(OtpAuth.setupUri(account).toString())!;
    expect(parsed.issuer, account.issuer);
    expect(parsed.label, account.label);
    expect(parsed.secret, account.secret);
  });
}
