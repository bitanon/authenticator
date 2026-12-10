import 'package:authenticator/features/vault/application/vault_actions.dart';
import 'package:authenticator/features/vault/domain/vault_data.dart';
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
    id = await h.setUp();
    await h.app.accountActions.add(id, testAccount(1));
  });

  tearDown(() => h.dispose());

  test('a new vault opens with the rest, under the same passphrase', () async {
    final work = await actions().create('Work');
    expect(names(), ['Personal', 'Work']);
    expect(h.accountsOf(work), isEmpty);
    h.app.session.lock();
    expect(await h.app.session.unlock(passphrase), isTrue);
    expect(names(), ['Personal', 'Work']);
  });

  test('switching vaults never asks for the passphrase', () async {
    final work = await actions().create('Work');
    await h.app.accountActions.add(work, testAccount(2));
    // Both vaults are open at once: no unlock between them.
    expect(h.accountsOf(id).single.issuer, 'Issuer 1');
    expect(h.accountsOf(work).single.issuer, 'Issuer 2');
    expect(h.app.isUnlocked, isTrue);
  });

  group('names', () {
    test('are checked against the vaults in use, ignoring case', () async {
      await expectLater(
        actions().create(' personal '),
        throwsA(isA<AppError>()),
      );
      final work = await actions().create('Work');
      await expectLater(
        actions().rename(work, 'PERSONAL'),
        throwsA(isA<AppError>()),
      );
      await actions().rename(work, 'Work ');
      expect(names(), ['Personal', 'Work']);
    });

    test('a vault is never added past the limit', () async {
      for (var i = 1; i < VaultData.maxVaults; i++) {
        await actions().create('Vault $i');
      }
      await expectLater(actions().create('One more'), throwsA(isA<AppError>()));
      expect(h.app.vaults, hasLength(VaultData.maxVaults));
    });
  });

  group('Archived vaults', () {
    test('archiving keeps the vault open, its data and the key', () async {
      await h.app.passphrase.enableBiometric();
      await actions().archive(id);
      expect(h.app.isUnlocked, isTrue);
      expect(h.app.vaults, isEmpty);
      expect(h.app.archivedVaults.single.record.archivedAt, h.clock.now());
      expect(h.accountsOf(id).single.issuer, 'Issuer 1');
      expect(h.keys.key, isNotNull);
      await expectLater(
        h.app.accountActions.add(id, testAccount(2)),
        throwsA(AppError.staleRevision),
      );
    });

    test('restoring brings back the same accounts', () async {
      await actions().archive(id);
      h.app.session.lock();
      expect(await h.app.session.unlock(passphrase), isTrue);
      await actions().restore(id);
      expect(names(), ['Personal']);
      expect(h.accountsOf(id).single.issuer, 'Issuer 1');
    });

    test('a restored vault is renamed when its name is taken', () async {
      await actions().archive(id);
      await actions().create('personal');
      await actions().restore(id);
      expect(names(), ['Personal 2', 'personal']);
    });

    test('delete forever removes only the archived vault it names', () async {
      final work = await actions().create('Work');
      final spare = await actions().create('Spare');
      await actions().archive(work);
      await actions().archive(spare);
      await actions().deleteForever(id);
      expect(names(), ['Personal']);
      await actions().deleteForever(work);
      expect([for (final v in h.app.archivedVaults) v.id], [spare]);
      expect(h.app.data.byId(work), isNull);
      h.app.session.lock();
      expect(await h.app.session.unlock(passphrase), isTrue);
      expect(h.app.data.byId(work), isNull);
    });
  });

  test('a chosen color stays through archive and restore', () async {
    await actions().setColor(id, 3);
    expect(h.app.data.byId(id)!.record.color, 3);
    await actions().archive(id);
    await actions().restore(id);
    expect(h.app.data.byId(id)!.record.color, 3);
    await expectLater(actions().setColor(id, -1), throwsA(isA<AppError>()));
  });

  test('needs the app unlocked', () async {
    h.app.session.lock();
    await expectLater(
      actions().create('Work'),
      throwsA(AppError.sessionChanged),
    );
  });
}
