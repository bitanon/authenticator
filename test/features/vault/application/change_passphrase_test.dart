import 'package:authenticator/features/vault/application/vault_actions.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

/// Changing a vault's passphrase, which only its passphrase allows, and
/// the biometric unlock choice that goes with it.
void main() {
  late Harness h;
  late String id;
  VaultActions actions() => h.app.vaultActions;

  setUp(() async {
    h = await Harness.create();
    id = await h.createVault('Personal');
    await h.app.accountActions.add(testAccount(1));
  });

  tearDown(() => h.dispose());

  Future<void> change({bool? biometric}) => actions().changePassphrase(
    current: passphrase,
    next: otherPassphrase,
    biometric: biometric,
  );

  test('needs the current passphrase', () async {
    await expectLater(
      actions().changePassphrase(current: otherPassphrase, next: passphrase),
      throwsA(AppError.wrongCredential),
    );
  });

  test('refuses the current one again, without a wrong try', () async {
    final blob = h.app.store.blob(id);
    await expectLater(
      actions().changePassphrase(current: passphrase, next: passphrase),
      throwsA(isA<AppError>()),
    );
    expect(h.app.store.blob(id), blob);
    expect(h.app.session.waitFor(id), Duration.zero);
  });

  test('shows the backup reminder, as old backups need the old one', () async {
    await h.app.backups.markBackedUp([id]);
    expect(h.app.vaultById(id)!.needsBackup, isFalse);
    h.clock.advance(const Duration(minutes: 1));
    await change();
    expect(h.app.vaultById(id)!.needsBackup, isTrue);
  });

  test('seals the vault under the new one only', () async {
    await change();
    await h.app.accountActions.add(testAccount(2));
    h.app.session.lock();
    await expectLater(
      h.app.session.unlock(id, passphrase),
      throwsA(AppError.wrongCredential),
    );
    h.clock.advance(const Duration(minutes: 1));
    expect(await h.app.session.unlock(id, otherPassphrase), isTrue);
    expect(h.app.accounts, hasLength(2));
  });

  group('biometric unlock', () {
    test('kept on, the cached key is replaced', () async {
      await actions().enableBiometric();
      final oldKey = h.keys.keys[id];
      await change(biometric: true);
      expect(h.keys.keys[id], isNot(oldKey));
      expect(h.keys.keys[id], h.app.session.current!.key);
      h.app.session.lock();
      expect(await h.app.session.unlockWithCachedKey(id), isTrue);
    });

    test('turned on, the new key is cached after one check', () async {
      await change(biometric: true);
      expect(h.keys.checks, 1);
      expect(h.app.biometricEnabled, isTrue);
      h.app.session.lock();
      expect(await h.app.session.unlockWithCachedKey(id), isTrue);
    });

    test('turned off, the cached key is removed', () async {
      await actions().enableBiometric();
      await change(biometric: false);
      expect(h.app.biometricEnabled, isFalse);
      expect(h.keys.keys, isEmpty);
    });

    /// The passphrase changed even though biometric unlock is off.
    Future<void> expectChangedWithItOff() async {
      expect(h.app.biometricEnabled, isFalse);
      expect(h.keys.keys, isEmpty);
      h.app.session.lock();
      expect(await h.app.session.unlock(id, otherPassphrase), isTrue);
    }

    test('a check that fails when turning it on leaves it off', () async {
      h.keys.failChecks = true;
      await change(biometric: true);
      await expectChangedWithItOff();
    });

    test('a check that fails when replacing the key turns it off', () async {
      await actions().enableBiometric();
      h.keys.failSaves = true;
      await change(biometric: true);
      await expectChangedWithItOff();
    });
  });
}
