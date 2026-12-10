import 'package:authenticator/features/vault/application/vault_actions.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

/// A biometric check in place of a vault's passphrase, where biometric
/// unlock is on, and the passphrase to turn it off.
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

  group('in place of the passphrase', () {
    test('deletes a vault after the check', () async {
      await actions().enableBiometric();
      await actions().trash(id, null);
      expect(names(), isEmpty);
      expect(h.app.deletedVaults.single.id, id);
      expect(h.keys.keys, isEmpty);
    });

    test('a failed check changes nothing', () async {
      await actions().enableBiometric();
      h.keys.failReads = true;
      await expectLater(
        actions().trash(id, null),
        throwsA(AppError.biometricNotPassed),
      );
      expect(names(), ['Personal']);
      expect(h.app.vaultById(id)!.biometric, isTrue);
    });

    test('a key that is gone turns it off and says so', () async {
      await actions().enableBiometric();
      h.keys.keys.remove(id);
      await expectLater(
        actions().trash(id, null),
        throwsA(AppError.biometricStopped),
      );
      expect(names(), ['Personal']);
      expect(h.app.vaultById(id)!.biometric, isFalse);
    });

    test('is refused when biometric unlock is off', () async {
      await expectLater(
        actions().trash(id, null),
        throwsA(AppError.biometricNotPassed),
      );
      expect(names(), ['Personal']);
    });

    test('changes the passphrase after the check', () async {
      await actions().enableBiometric();
      await actions().changePassphrase(current: null, next: otherPassphrase);
      h.app.session.lock();
      await h.app.session.unlock(id, otherPassphrase);
      expect(h.app.accounts, hasLength(1));
    });

    test('opens the vault an account moves to', () async {
      final target = await h.createVault('Work', secret: otherPassphrase);
      await actions().enableBiometric();
      h.app.session.lock();
      await h.app.session.unlock(id, passphrase);
      final account = h.app.accounts.single;
      expect(
        await h.app.accountActions.transfer(
          account.id,
          targetId: target,
          passphrase: null,
          move: true,
        ),
        isTrue,
      );
      expect(h.app.accounts, isEmpty);
    });
  });

  test('turning biometric unlock off needs the passphrase', () async {
    await actions().enableBiometric();
    await expectLater(
      actions().disableBiometric('Wrong horse 1!'),
      throwsA(AppError.wrongCredential),
    );
    expect(h.app.vaultById(id)!.biometric, isTrue);
    expect(h.keys.keys, contains(id));
    h.clock.advance(const Duration(seconds: 2)); // Past the wrong-try wait.
    await actions().disableBiometric(passphrase);
    expect(h.app.vaultById(id)!.biometric, isFalse);
    expect(h.keys.keys, isEmpty);
  });
}
