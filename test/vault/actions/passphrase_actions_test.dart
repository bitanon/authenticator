import 'package:authenticator/shared/errors.dart';
import 'package:authenticator/vault/actions/passphrase_actions.dart';
import 'package:authenticator/vault/model/vault_name.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

/// Setting the passphrase on first run, and turning biometric unlock on and
/// off.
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
}
