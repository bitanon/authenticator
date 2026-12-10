import 'dart:typed_data';

import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/session/passphrase_wait.dart';
import 'package:authenticator/vault/session/session_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late Harness h;
  late String id;
  SessionController session() => h.app.session;

  setUp(() async {
    h = await Harness.create();
    id = await h.setUp();
    await h.app.accountActions.add(id, testAccount(1));
  });

  tearDown(() => h.dispose());

  test('one unlock opens every vault, archived ones included', () async {
    final work = await h.createVault('Work');
    await h.app.accountActions.add(work, testAccount(2));
    await h.app.vaultActions.archive(work);
    session().lock();
    expect(h.app.vaults, isEmpty);
    expect(h.accountsOf(id), isEmpty);
    expect(await session().unlock(passphrase), isTrue);
    expect(h.accountsOf(id).single.issuer, 'Issuer 1');
    expect(h.accountsOf(work).single.issuer, 'Issuer 2');
    expect(h.app.archivedVaults.single.id, work);
  });

  test(
    'a wrong passphrase makes the app wait, wherever it is retried',
    () async {
      session().lock();
      await expectLater(
        session().unlock('Wrong horse 1!'),
        throwsA(AppError.wrongCredential),
      );
      expect(session().wait, const Duration(seconds: 1));
      // Every other passphrase check waits the same.
      await expectLater(
        h.app.store.queue(
          () => session().credentials.checkPassphrase(passphrase),
        ),
        throwsA(AppError.tooManyTries),
      );
      h.clock.advance(const Duration(seconds: 1));
      await expectLater(
        session().unlock('Wrong horse 2!'),
        throwsA(AppError.wrongCredential),
      );
      expect(session().wait, const Duration(seconds: 2));
      h.clock.advance(const Duration(seconds: 2));
      expect(await session().unlock(passphrase), isTrue);
      expect(session().wait, Duration.zero);
      expect(h.app.store.lock.wrongTries, isNull);
    },
  );

  test('the wait outlasts a restart of the app', () async {
    session().lock();
    await expectLater(
      session().unlock('Wrong horse 1!'),
      throwsA(AppError.wrongCredential),
    );
    final restarted = await h.secondWindow();
    addTearDown(restarted.dispose);
    expect(restarted.session.wait, const Duration(seconds: 1));
    await expectLater(
      restarted.session.unlock(passphrase),
      throwsA(AppError.tooManyTries),
    );
  });

  test('a clock set back waits no longer than the longest wait', () async {
    session().lock();
    await expectLater(
      session().unlock('Wrong horse 1!'),
      throwsA(AppError.wrongCredential),
    );
    h.clock.advance(const Duration(hours: -5));
    expect(session().wait, PassphraseWait.max);
    await expectLater(
      session().unlock(passphrase),
      throwsA(AppError.tooManyTries),
    );
    h.clock.advance(PassphraseWait.max);
    expect(await session().unlock(passphrase), isTrue);
  });

  test('a lock cancels an unlock that is still waiting', () async {
    session().lock();
    final pending = session().unlock(passphrase);
    session().lock();
    expect(await pending, isFalse);
    expect(h.app.isUnlocked, isFalse);
  });

  test('an unlock no longer requested leaves the app locked', () async {
    session().lock();
    expect(
      await session().unlock(passphrase, stillRequested: () => false),
      isFalse,
    );
    expect(h.app.isUnlocked, isFalse);
  });

  test('locking wipes the key and refuses queued work', () async {
    final key = session().current!.key;
    session().lock();
    expect(key, everyElement(0));
    await expectLater(
      h.app.accountActions.add(id, testAccount(2)),
      throwsA(AppError.sessionChanged),
    );
  });

  group('biometric unlock', () {
    setUp(() => h.app.passphrase.enableBiometric());

    test('opens with the cached key', () async {
      expect(h.keys.key, session().current!.key);
      session().lock();
      expect(await session().unlockWithCachedKey(), isTrue);
      expect(h.accountsOf(id), hasLength(1));
    });

    test('a cancelled check leaves the app locked', () async {
      session().lock();
      h.keys.failReads = true;
      expect(await session().unlockWithCachedKey(), isFalse);
      expect(h.app.biometricEnabled, isTrue);
    });

    test('a key that is gone turns it off', () async {
      session().lock();
      h.keys.key = null;
      await expectLater(
        session().unlockWithCachedKey(),
        throwsA(AppError.biometricStopped),
      );
      expect(h.app.biometricEnabled, isFalse);
    });

    test('a key that no longer fits is forgotten', () async {
      session().lock();
      h.keys.key = Uint8List(32);
      await expectLater(
        session().unlockWithCachedKey(),
        throwsA(AppError.biometricStopped),
      );
      expect(h.keys.key, isNull);
      expect(h.app.biometricEnabled, isFalse);
    });
  });

  group('access re-check', () {
    test('passes within a minute of the last check', () async {
      expect(await session().verifyAccess(), isTrue);
      h.clock.advance(const Duration(seconds: 61));
      expect(await session().verifyAccess(), isFalse);
      await session().confirmPassphrase(passphrase);
      expect(await session().verifyAccess(), isTrue);
    });

    test('a wrong passphrase does not start the grace period', () async {
      h.clock.advance(const Duration(minutes: 2));
      await expectLater(
        session().confirmPassphrase('Wrong horse 1!'),
        throwsA(AppError.wrongCredential),
      );
      expect(await session().verifyAccess(), isFalse);
    });

    test('passes with biometrics after the grace period', () async {
      await h.app.passphrase.enableBiometric();
      h.clock.advance(const Duration(minutes: 2));
      expect(await session().verifyAccess(), isTrue);
      h.clock.advance(const Duration(minutes: 2));
      h.keys.failReads = true;
      expect(await session().verifyAccess(), isFalse);
    });

    test('forgets a cached key that no longer fits', () async {
      await h.app.passphrase.enableBiometric();
      h.clock.advance(const Duration(minutes: 2));
      h.keys.key = Uint8List(32);
      expect(await session().verifyAccess(), isFalse);
      expect(h.keys.key, isNull);
      expect(h.app.biometricEnabled, isFalse);
    });

    test('a wrong passphrase starts the wait, the right one ends it', () async {
      h.clock.advance(const Duration(minutes: 2));
      await expectLater(
        session().confirmPassphrase('Wrong horse 1!'),
        throwsA(AppError.wrongCredential),
      );
      expect(h.app.store.lock.wrongTries?.count, 1);
      await expectLater(
        session().confirmPassphrase(passphrase),
        throwsA(AppError.tooManyTries),
      );
      h.clock.advance(const Duration(seconds: 1));
      await session().confirmPassphrase(passphrase);
      expect(h.app.store.lock.wrongTries, isNull);
      expect(await session().verifyAccess(), isTrue);
    });

    test('needs the app unlocked', () async {
      session().lock();
      await expectLater(
        session().verifyAccess(),
        throwsA(AppError.sessionChanged),
      );
    });
  });

  test('auto-lock follows the settings and locks every vault', () async {
    await h.createVault('Work');
    final lockAfter = h.app.settings.lockAfter;
    h.clock.advance(lockAfter - const Duration(seconds: 1));
    session().autoLock.touch();
    h.clock.advance(const Duration(seconds: 2));
    expect(session().autoLock.check(), isFalse);
    h.clock.advance(lockAfter);
    expect(session().autoLock.check(), isTrue);
    expect(h.app.isUnlocked, isFalse);
    expect(h.app.vaults, isEmpty);
  });

  test('a save from another window locks the app', () async {
    final other = await h.secondWindow();
    addTearDown(other.dispose);
    expect(await other.session.unlock(passphrase), isTrue);
    await other.vaultActions.rename(id, 'Renamed');
    await expectLater(
      h.app.accountActions.add(id, testAccount(2)),
      throwsA(AppError.staleRevision),
    );
    expect(h.app.isUnlocked, isFalse);
    expect(await session().unlock(passphrase), isTrue);
    expect(h.app.data.byId(id)!.record.name, 'Renamed');
    expect(await h.app.accountActions.add(id, testAccount(2)), isTrue);
    expect(h.accountsOf(id), hasLength(2));
  });
}
