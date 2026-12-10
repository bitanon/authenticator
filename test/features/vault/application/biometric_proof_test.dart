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

  Future<void> changeWithBiometrics() =>
      actions().changePassphrase(current: null, next: otherPassphrase);

  group('in place of the passphrase', () {
    test('a failed check changes nothing', () async {
      await actions().enableBiometric();
      final blob = h.app.store.blob(id);
      h.keys.failReads = true;
      await expectLater(
        changeWithBiometrics(),
        throwsA(AppError.biometricNotPassed),
      );
      expect(h.app.store.blob(id), blob);
      expect(h.app.vaultById(id)!.biometric, isTrue);
    });

    test('a key that is gone turns it off and says so', () async {
      await actions().enableBiometric();
      final blob = h.app.store.blob(id);
      h.keys.keys.remove(id);
      await expectLater(
        changeWithBiometrics(),
        throwsA(AppError.biometricStopped),
      );
      expect(h.app.store.blob(id), blob);
      expect(h.app.vaultById(id)!.biometric, isFalse);
    });

    test('is refused when biometric unlock is off', () async {
      final blob = h.app.store.blob(id);
      await expectLater(
        changeWithBiometrics(),
        throwsA(AppError.biometricNotPassed),
      );
      expect(h.app.store.blob(id), blob);
    });

    test('changes the passphrase after the check', () async {
      await actions().enableBiometric();
      await changeWithBiometrics();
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
