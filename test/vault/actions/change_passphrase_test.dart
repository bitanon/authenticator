import 'package:authenticator/shared/errors.dart';
import 'package:authenticator/vault/actions/passphrase_actions.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

/// Changing the app's passphrase, which only the passphrase allows, and the
/// biometric unlock choice that goes with it.
void main() {
  late Harness h;
  late String id;
  PassphraseActions actions() => h.app.passphrase;

  setUp(() async {
    h = await Harness.create();
    id = await h.setUp();
    await h.app.accountActions.add(id, testAccount(1));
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
    final data = h.app.store.data;
    await expectLater(
      actions().changePassphrase(current: passphrase, next: passphrase),
      throwsA(isA<AppError>()),
    );
    expect(h.app.store.data, data);
    expect(h.app.session.wait, Duration.zero);
  });

  test('shows the backup reminder, as old backups need the old one', () async {
    await h.app.backups.markBackedUp(h.clock.now());
    expect(h.app.needsBackup, isFalse);
    h.clock.advance(const Duration(minutes: 1));
    await change();
    expect(h.app.needsBackup, isTrue);
  });

  test('seals every vault under the new one only, with a new salt', () async {
    final work = await h.createVault('Work');
    await h.app.accountActions.add(work, testAccount(2));
    final salt = h.app.session.current!.salt;
    await change();
    expect(h.app.session.current!.salt, isNot(salt));
    h.app.session.lock();
    await expectLater(
      h.app.session.unlock(passphrase),
      throwsA(AppError.wrongCredential),
    );
    h.clock.advance(const Duration(minutes: 1));
    expect(await h.app.session.unlock(otherPassphrase), isTrue);
    expect(h.accountsOf(id), hasLength(1));
    expect(h.accountsOf(work), hasLength(1));
  });

  test('saves one revision, which also ends the wait', () async {
    await expectLater(
      actions().changePassphrase(current: otherPassphrase, next: passphrase),
      throwsA(AppError.wrongCredential),
    );
    h.clock.advance(const Duration(seconds: 1));
    final number = h.app.store.revision.number;
    await change();
    expect(h.app.store.revision.number, number + 1);
    expect(h.app.store.lock.wrongTries, isNull);
  });

  group('biometric unlock', () {
    test('turned on, the change saves one revision', () async {
      final number = h.app.store.revision.number;
      await change(biometric: true);
      expect(h.app.store.revision.number, number + 1);
      expect(h.app.biometricEnabled, isTrue);
    });

    test('kept on, the cached key is replaced', () async {
      await actions().enableBiometric();
      final oldKey = h.keys.key;
      await change(biometric: true);
      expect(h.keys.key, isNot(oldKey));
      expect(h.keys.key, h.app.session.current!.key);
      h.app.session.lock();
      expect(await h.app.session.unlockWithCachedKey(), isTrue);
    });

    test('turned on, the new key is cached after one check', () async {
      await change(biometric: true);
      expect(h.keys.checks, 1);
      expect(h.app.biometricEnabled, isTrue);
      h.app.session.lock();
      expect(await h.app.session.unlockWithCachedKey(), isTrue);
    });

    test('turned off, the cached key is removed', () async {
      await actions().enableBiometric();
      await change(biometric: false);
      expect(h.app.biometricEnabled, isFalse);
      expect(h.keys.key, isNull);
    });

    /// The passphrase changed even though biometric unlock is off.
    Future<void> expectChangedWithItOff() async {
      expect(h.app.biometricEnabled, isFalse);
      expect(h.keys.key, isNull);
      h.app.session.lock();
      expect(await h.app.session.unlock(otherPassphrase), isTrue);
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
