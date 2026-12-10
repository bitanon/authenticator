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

  group('Archived vaults', () {
    test(
      'archiving locks the vault and keeps its data and biometric key',
      () async {
        await actions().enableBiometric();
        final blob = h.app.store.blob(id);
        await actions().archive(id);
        expect(h.app.isUnlocked, isFalse);
        expect(h.app.vaults, isEmpty);
        expect(h.app.activeId, isNull);
        expect(h.app.archivedVaults.single.archivedAt, h.clock.now());
        expect(h.app.archivedVaults.single.biometric, isTrue);
        expect(h.keys.keys, contains(id));
        expect(h.app.store.blob(id), blob);
        await expectLater(
          h.app.session.unlock(id, passphrase),
          throwsA(AppError.staleRevision),
        );
      },
    );

    test('a restored vault opens with biometrics again', () async {
      await actions().enableBiometric();
      await actions().archive(id);
      await actions().restore(id);
      expect(h.app.vaultById(id)!.biometric, isTrue);
      expect(await h.app.session.unlockWithCachedKey(id), isTrue);
      expect(h.app.accounts.single.issuer, 'Issuer 1');
    });

    test(
      'restoring opens the same accounts with the same passphrase',
      () async {
        await actions().archive(id);
        await actions().restore(id);
        expect(h.app.activeId, id);
        expect(await h.app.session.unlock(id, passphrase), isTrue);
        expect(h.app.accounts.single.issuer, 'Issuer 1');
      },
    );

    test('a restored vault is renamed when its name is taken', () async {
      await actions().archive(id);
      await h.createVault('personal');
      await actions().restore(id);
      expect(names(), ['Personal 2', 'personal']);
    });

    test(
      'delete forever removes only the archived vault it names, with its key',
      () async {
        final work = await h.createVault('Work');
        await actions().enableBiometric();
        final spare = await h.createVault('Spare');
        await actions().enableBiometric();
        await actions().archive(work);
        await actions().archive(spare);
        await actions().deleteForever(id);
        expect(names(), ['Personal']);
        await actions().deleteForever(work);
        expect([for (final v in h.app.archivedVaults) v.id], [spare]);
        expect(h.app.store.blobs.keys, unorderedEquals([id, spare]));
        expect(h.keys.keys.keys, [spare]);
      },
    );
  });

  test('a chosen color stays through archive and restore', () async {
    await actions().setColor(id, 3);
    expect(h.app.vaultById(id)!.color, 3);
    await actions().archive(id);
    await actions().restore(id);
    expect(h.app.vaultById(id)!.color, 3);
    await expectLater(
      actions().setColor(id, -1),
      throwsA(isA<AppError>()),
    );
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
        actions().enableBiometric(),
        throwsA(AppError.biometricCheckFailed),
      );
      expect(h.app.biometricEnabled, isFalse);
      h.keys.failChecks = false;
      await actions().enableBiometric();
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
      await actions().enableBiometric();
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
