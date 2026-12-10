import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/actions/passphrase_actions.dart';
import 'package:authenticator/vault/rules/vault_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

/// Setting the passphrase on first run, changing it, and turning biometric
/// unlock on and off.
void main() {
  late Harness h;
  PassphraseActions actions() => h.app.passphrase;

  setUp(() async => h = await Harness.create());

  tearDown(() => h.dispose());

  group('first run', () {
    test('sets the passphrase and unlocks with one vault', () async {
      expect(h.app.hasPassphrase, isFalse);
      await actions().setUp(passphrase);
      expect(h.app.hasPassphrase, isTrue);
      expect(h.app.isUnlocked, isTrue);
      expect(h.app.vaults.single.name, defaultVaultName);
      expect(h.app.biometricEnabled, isFalse);
      h.app.session.lock();
      expect(await h.app.session.unlock(passphrase), isTrue);
    });

    test('needs a passphrase that meets the rule', () async {
      await expectLater(actions().setUp('short'), throwsA(isA<AppError>()));
      expect(h.app.hasPassphrase, isFalse);
    });

    test('happens once, even from two windows', () async {
      final other = await h.secondWindow();
      addTearDown(other.dispose);
      await other.passphrase.setUp(otherPassphrase);
      await expectLater(
        actions().setUp(passphrase),
        throwsA(AppError.staleRevision),
      );
      expect(h.app.isUnlocked, isFalse);
      expect(await h.app.session.unlock(otherPassphrase), isTrue);
    });

    test('with biometrics caches the key after one check', () async {
      await actions().setUp(passphrase, biometric: true);
      expect(h.keys.checks, 1);
      expect(h.app.biometricEnabled, isTrue);
      expect(h.keys.key, h.app.session.current!.key);
      h.app.session.lock();
      expect(await h.app.session.unlockWithCachedKey(), isTrue);
    });

    test('a failed check sets nothing, and a retry works', () async {
      final revision = h.app.store.revision;
      h.keys.failChecks = true;
      await expectLater(
        actions().setUp(passphrase, biometric: true),
        throwsA(AppError.biometricSetupFailed),
      );
      expect(h.app.hasPassphrase, isFalse);
      expect(h.app.store.revision, revision);
      expect(h.keys.key, isNull);
      h.keys.failChecks = false;
      await actions().setUp(passphrase, biometric: true);
      expect(h.app.biometricEnabled, isTrue);
    });
  });

  group('biometric unlock', () {
    setUp(() => h.setUp());

    test('from Settings asks once and stays off on failure', () async {
      h.keys.failChecks = true;
      await expectLater(
        actions().enableBiometric(),
        throwsA(AppError.biometricCheckFailed),
      );
      expect(h.app.biometricEnabled, isFalse);
      h.keys.failChecks = false;
      await actions().enableBiometric();
      expect(h.keys.checks, 2);
      expect(h.app.biometricEnabled, isTrue);
    });

    test('needs a device with biometrics', () async {
      await expectLater(
        actions().requireBiometric(),
        throwsA(AppError.biometricUnavailable),
      );
      h.keys.supportsBiometric = true;
      await actions().requireBiometric();
      h.keys.hasBiometrics = false;
      await expectLater(
        actions().requireBiometric(),
        throwsA(AppError.biometricUnavailable),
      );
    });

    test('is offered once, and only with consent', () async {
      await actions().enrollBiometric(() async => false);
      expect(h.app.biometricEnabled, isFalse);
      await actions().enrollBiometric(() async => true);
      expect(h.app.biometricEnabled, isTrue);
      var asked = false;
      await actions().enrollBiometric(() async => asked = true);
      expect(asked, isFalse);
    });

    test('turning it off needs the passphrase', () async {
      await actions().enableBiometric();
      await expectLater(
        actions().disableBiometric('Wrong horse 1!'),
        throwsA(AppError.wrongCredential),
      );
      expect(h.app.biometricEnabled, isTrue);
      expect(h.keys.key, isNotNull);
      h.clock.advance(const Duration(seconds: 2)); // Past the wait.
      final number = h.app.store.revision.number;
      await actions().disableBiometric(passphrase);
      expect(h.app.biometricEnabled, isFalse);
      expect(h.keys.key, isNull);
      // Turning it off and ending the wait are one save.
      expect(h.app.store.revision.number, number + 1);
      expect(h.app.store.lock.wrongTries, isNull);
    });
  });

  /// Changing the passphrase, which only the passphrase allows, and the
  /// biometric unlock choice that goes with it.
  group('change passphrase', () {
    late String id;

    setUp(() async {
      id = await h.setUp();
      await h.app.accountActions.add(id, testAccount(1));
    });

    Future<bool> change({bool? biometric}) => actions().changePassphrase(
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

    test(
      'shows the backup reminder, as old backups need the old one',
      () async {
        await h.app.backups.markBackedUp(h.clock.now());
        expect(h.app.needsBackup, isFalse);
        h.clock.advance(const Duration(minutes: 1));
        await change();
        expect(h.app.needsBackup, isTrue);
      },
    );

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
        expect(await change(biometric: true), isTrue);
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
        expect(await change(biometric: false), isFalse);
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
        expect(await change(biometric: true), isFalse);
        await expectChangedWithItOff();
      });

      test('a check that fails when replacing the key turns it off', () async {
        await actions().enableBiometric();
        h.keys.failSaves = true;
        expect(await change(biometric: true), isFalse);
        await expectChangedWithItOff();
      });
    });
  });
}
