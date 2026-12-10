import 'dart:typed_data';

import 'package:authenticator/features/vault/application/passphrase_wait.dart';
import 'package:authenticator/features/vault/application/session_controller.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

void main() {
  late Harness h;
  late String id;
  SessionController session() => h.app.session;

  setUp(() async {
    h = await Harness.create();
    id = await h.createVault('Personal');
    await h.app.accountActions.add(testAccount(1));
  });

  tearDown(() => h.dispose());

  test('unlock opens the vault and records it as last used', () async {
    final second = await h.createVault('Work');
    expect(h.app.activeId, second);
    session().lock();
    expect(await session().unlock(id, passphrase), isTrue);
    expect(h.app.openId, id);
    expect(h.app.activeId, id);
    expect(h.app.accounts.single.issuer, 'Issuer 1');
  });

  test(
    'a wrong passphrase makes the vault wait, wherever it is retried',
    () async {
      session().lock();
      await expectLater(
        session().unlock(id, 'Wrong horse 1!'),
        throwsA(AppError.wrongCredential),
      );
      expect(session().waitFor(id), const Duration(seconds: 1));
      // Every other passphrase check waits the same.
      await expectLater(
        session().checkPassphrase(id, passphrase),
        throwsA(AppError.tooManyTries),
      );
      h.clock.advance(const Duration(seconds: 1));
      await expectLater(
        session().unlock(id, 'Wrong horse 2!'),
        throwsA(AppError.wrongCredential),
      );
      expect(session().waitFor(id), const Duration(seconds: 2));
      h.clock.advance(const Duration(seconds: 2));
      expect(await session().unlock(id, passphrase), isTrue);
      expect(session().waitFor(id), Duration.zero);
    },
  );

  test('the wait outlasts a restart of the app', () async {
    session().lock();
    await expectLater(
      session().unlock(id, 'Wrong horse 1!'),
      throwsA(AppError.wrongCredential),
    );
    final restarted = await h.secondWindow();
    addTearDown(restarted.dispose);
    expect(restarted.session.waitFor(id), const Duration(seconds: 1));
    await expectLater(
      restarted.session.unlock(id, passphrase),
      throwsA(AppError.tooManyTries),
    );
  });

  test('a clock set back waits no longer than the longest wait', () async {
    session().lock();
    await expectLater(
      session().unlock(id, 'Wrong horse 1!'),
      throwsA(AppError.wrongCredential),
    );
    h.clock.advance(const Duration(hours: -5));
    expect(session().waitFor(id), PassphraseWait.max);
    await expectLater(
      session().unlock(id, passphrase),
      throwsA(AppError.tooManyTries),
    );
    h.clock.advance(PassphraseWait.max);
    expect(await session().unlock(id, passphrase), isTrue);
    expect(h.app.vaultById(id)!.wrongTries, isNull);
  });

  test('a lock cancels an unlock that is still waiting', () async {
    session().lock();
    final pending = session().unlock(id, passphrase);
    session().lock();
    expect(await pending, isFalse);
    expect(h.app.isUnlocked, isFalse);
  });

  test('locking wipes the key and refuses queued work', () async {
    final key = session().current!.key;
    session().lock();
    expect(key, everyElement(0));
    await expectLater(
      h.app.accountActions.add(testAccount(2)),
      throwsA(AppError.sessionChanged),
    );
  });

  group('biometric unlock', () {
    setUp(() => h.app.vaultActions.enableBiometric());

    test('opens with the cached key', () async {
      expect(h.keys.keys[id], session().current!.key);
      session().lock();
      expect(await session().unlockWithCachedKey(id), isTrue);
      expect(h.app.accounts, hasLength(1));
    });

    test('a cancelled check leaves the vault locked', () async {
      session().lock();
      h.keys.failReads = true;
      expect(await session().unlockWithCachedKey(id), isFalse);
      expect(h.app.vaultById(id)!.biometric, isTrue);
    });

    test('a key that is gone turns it off', () async {
      session().lock();
      h.keys.keys.remove(id);
      expect(await session().unlockWithCachedKey(id), isFalse);
      expect(h.app.vaultById(id)!.biometric, isFalse);
    });

    test('a key that no longer fits is forgotten', () async {
      session().lock();
      h.keys.keys[id] = Uint8List(32);
      expect(await session().unlockWithCachedKey(id), isFalse);
      expect(h.keys.keys, isEmpty);
      expect(h.app.vaultById(id)!.biometric, isFalse);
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
      await h.app.vaultActions.enableBiometric();
      h.clock.advance(const Duration(minutes: 2));
      expect(await session().verifyAccess(), isTrue);
      h.clock.advance(const Duration(minutes: 2));
      h.keys.failReads = true;
      expect(await session().verifyAccess(), isFalse);
    });

    test('needs an open vault', () async {
      session().lock();
      await expectLater(
        session().verifyAccess(),
        throwsA(AppError.sessionChanged),
      );
    });
  });

  test('auto-lock follows the settings', () async {
    final lockAfter = h.app.settings.lockAfter;
    h.clock.advance(lockAfter - const Duration(seconds: 1));
    session().autoLock.touch();
    h.clock.advance(const Duration(seconds: 2));
    expect(session().autoLock.check(), isFalse);
    h.clock.advance(lockAfter);
    expect(session().autoLock.check(), isTrue);
    expect(h.app.isUnlocked, isFalse);
  });

  test('a save from another window locks the open vault', () async {
    final other = await h.secondWindow();
    addTearDown(other.dispose);
    await other.vaultActions.rename(id, 'Renamed');
    await expectLater(
      h.app.accountActions.add(testAccount(2)),
      throwsA(AppError.staleRevision),
    );
    expect(h.app.isUnlocked, isFalse);
    expect(h.app.vaultById(id)!.name, 'Renamed');
    expect(await session().unlock(id, passphrase), isTrue);
    expect(await h.app.accountActions.add(testAccount(2)), isTrue);
    expect(h.app.accounts, hasLength(2));
  });
}
