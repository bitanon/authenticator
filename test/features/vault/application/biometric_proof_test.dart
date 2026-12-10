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

  setUp(() async {
    h = await Harness.create();
    id = await h.createVault('Personal');
    await h.app.accountActions.add(testAccount(1));
  });

  tearDown(() => h.dispose());

  /// Work, with biometric unlock on when [biometric], while Personal is
  /// open again.
  Future<String> work({bool biometric = true}) async {
    final target = await h.createVault('Work', secret: otherPassphrase);
    if (biometric) await actions().enableBiometric();
    h.app.session.lock();
    await h.app.session.unlock(id, passphrase);
    return target;
  }

  /// Moves Personal's account to [target] after a biometric check.
  Future<bool> moveWithBiometrics(String target) =>
      h.app.accountActions.transfer(
        h.app.accounts.single.id,
        targetId: target,
        passphrase: null,
        move: true,
      );

  group('in place of the passphrase', () {
    test('a failed check changes nothing', () async {
      final target = await work();
      final blob = h.app.store.blob(target);
      h.keys.failReads = true;
      await expectLater(
        moveWithBiometrics(target),
        throwsA(AppError.biometricNotPassed),
      );
      expect(h.app.store.blob(target), blob);
      expect(h.app.accounts, hasLength(1));
      expect(h.app.vaultById(target)!.biometric, isTrue);
    });

    test('a key that is gone turns it off and says so', () async {
      final target = await work();
      h.keys.keys.remove(target);
      await expectLater(
        moveWithBiometrics(target),
        throwsA(AppError.biometricStopped),
      );
      expect(h.app.accounts, hasLength(1));
      expect(h.app.vaultById(target)!.biometric, isFalse);
    });

    test('is refused when biometric unlock is off', () async {
      final target = await work(biometric: false);
      await expectLater(
        moveWithBiometrics(target),
        throwsA(AppError.biometricNotPassed),
      );
      expect(h.app.accounts, hasLength(1));
    });

    test('opens the vault an account moves to', () async {
      expect(await moveWithBiometrics(await work()), isTrue);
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
