import 'package:authenticator/features/vault/application/vault_actions.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

void main() {
  late Harness h;
  late String id;
  VaultActions actions() => h.app.vaultActions;
  List<String> names() => [for (final v in h.app.vaults) v.name];

  setUp(() async {
    h = await Harness.create();
    id = await h.createVault('Personal');
    await h.app.accountActions.add(testAccount(1));
  });

  tearDown(() => h.dispose());

  group('names', () {
    test('are checked against the vaults in use, ignoring case', () async {
      await expectLater(
        actions().create(' personal ', passphrase),
        throwsA(isA<AppError>()),
      );
      final work = await h.createVault('Work');
      await expectLater(
        actions().rename(work, 'PERSONAL'),
        throwsA(isA<AppError>()),
      );
      await actions().rename(work, 'Work ');
      expect(names(), ['Personal', 'Work']);
    });

    test('a new vault needs a passphrase that meets the rule', () async {
      await expectLater(
        actions().create('Work', 'short'),
        throwsA(isA<AppError>()),
      );
      expect(names(), ['Personal']);
    });
  });

  group('Deleted vaults', () {
    test('a wrong passphrase leaves the vault in use', () async {
      await expectLater(
        actions().trash(id, 'Wrong horse 1!'),
        throwsA(AppError.wrongCredential),
      );
      expect(names(), ['Personal']);
      expect(h.app.isUnlocked, isTrue);
    });

    test(
      'deleting locks the vault, keeps its data and drops its key',
      () async {
        await actions().setBiometric(true);
        final blob = h.app.store.blob(id);
        await actions().trash(id, passphrase);
        expect(h.app.isUnlocked, isFalse);
        expect(h.app.vaults, isEmpty);
        expect(h.app.activeId, isNull);
        expect(h.app.deletedVaults.single.deletedAt, h.clock.now());
        expect(h.app.deletedVaults.single.biometric, isFalse);
        expect(h.keys.keys, isEmpty);
        expect(h.app.store.blob(id), blob);
        await expectLater(
          h.app.session.unlock(id, passphrase),
          throwsA(AppError.staleRevision),
        );
      },
    );

    test(
      'restoring opens the same accounts with the same passphrase',
      () async {
        await actions().trash(id, passphrase);
        await actions().restore(id);
        expect(h.app.activeId, id);
        expect(await h.app.session.unlock(id, passphrase), isTrue);
        expect(h.app.accounts.single.issuer, 'Issuer 1');
      },
    );

    test('a restored vault is renamed when its name is taken', () async {
      await actions().trash(id, passphrase);
      await h.createVault('personal');
      await actions().restore(id);
      expect(names(), ['Personal 2', 'personal']);
    });

    test('delete forever and empty remove only deleted vaults', () async {
      final work = await h.createVault('Work');
      final spare = await h.createVault('Spare');
      await actions().trash(work, passphrase);
      await actions().trash(spare, passphrase);
      await actions().deleteForever(id);
      expect(names(), ['Personal']);
      await actions().deleteForever(work);
      expect([for (final v in h.app.deletedVaults) v.id], [spare]);
      await actions().emptyDeleted();
      expect(h.app.deletedVaults, isEmpty);
      expect(h.app.store.blobs.keys, [id]);
    });
  });

  group('turning on biometric unlock', () {
    test('a new vault saves its key with one check', () async {
      await actions().create('Work', passphrase, biometric: true);
      final work = h.app.openId!;
      expect(h.keys.checks, 1);
      expect(h.app.vaultById(work)!.biometric, isTrue);
      expect(h.keys.keys[work], h.app.session.current!.key);
      h.app.session.lock();
      expect(await h.app.session.unlockWithCachedKey(work), isTrue);
    });

    test('a failed check creates nothing, and a retry works', () async {
      final revision = h.app.store.revision;
      h.keys.failChecks = true;
      await expectLater(
        actions().create('Work', passphrase, biometric: true),
        throwsA(AppError.biometricSetupFailed),
      );
      expect(names(), ['Personal']);
      expect(h.app.store.revision, revision);
      expect(h.keys.keys, isEmpty);
      h.keys.failChecks = false;
      await actions().create('Work', passphrase, biometric: true);
      expect(names(), ['Personal', 'Work']);
      expect(h.app.vaultById(h.app.openId!)!.biometric, isTrue);
    });

    test('from Settings asks once and keeps it off on failure', () async {
      h.keys.failChecks = true;
      await expectLater(
        actions().setBiometric(true),
        throwsA(AppError.biometricCheckFailed),
      );
      expect(h.app.biometricEnabled, isFalse);
      h.keys.failChecks = false;
      await actions().setBiometric(true);
      expect(h.keys.checks, 2);
      expect(h.app.biometricEnabled, isTrue);
    });
  });

  group('change passphrase', () {
    test('needs the current passphrase', () async {
      await expectLater(
        actions().changePassphrase(current: otherPassphrase, next: passphrase),
        throwsA(AppError.wrongCredential),
      );
    });

    test('seals the vault under the new one only', () async {
      await actions().changePassphrase(
        current: passphrase,
        next: otherPassphrase,
      );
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

    test('replaces the cached biometric key', () async {
      await actions().setBiometric(true);
      final oldKey = h.keys.keys[id];
      await actions().changePassphrase(
        current: passphrase,
        next: otherPassphrase,
      );
      expect(h.keys.keys[id], isNot(oldKey));
      expect(h.keys.keys[id], h.app.session.current!.key);
      h.app.session.lock();
      expect(await h.app.session.unlockWithCachedKey(id), isTrue);
    });
  });
}
