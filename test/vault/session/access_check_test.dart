import 'dart:typed_data';

import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/vault/session/access_check.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';

void main() {
  late Harness h;

  setUp(() async {
    h = await Harness.create();
    await h.setUp();
  });

  tearDown(() => h.dispose());

  AccessCheck check() => h.app.checkAccess()!;

  /// Moves past the grace period of the last check.
  void later() => h.clock.advance(const Duration(minutes: 2));

  test('there is none while the app is locked', () {
    h.app.session.lock();
    expect(h.app.checkAccess(), isNull);
  });

  test('passes without asking within the grace period', () async {
    expect(await check().quick(), isTrue);
    later();
    expect(await check().quick(), isFalse);
  });

  test('the passphrase passes, and a wrong one starts the wait', () async {
    later();
    final access = check();
    await expectLater(
      access.passphrase('Wrong horse 1!'),
      throwsA(AppError.wrongCredential),
    );
    h.clock.advance(const Duration(seconds: 2));
    await access.passphrase(passphrase);
    expect(await check().quick(), isTrue);
  });

  test('biometrics pass while the cached key fits', () async {
    await h.app.passphrase.enableBiometric();
    later();
    final access = check();
    h.keys.failReads = true;
    await expectLater(
      access.biometrics(),
      throwsA(AppError.biometricNotPassed),
    );
    h.keys.failReads = false;
    await access.biometrics();
    later();
    h.keys.key = Uint8List(32);
    await expectLater(
      check().biometrics(),
      throwsA(AppError.biometricNotPassed),
    );
    expect(h.app.biometricEnabled, isFalse);
  });

  test('a lock ends the check', () async {
    later();
    final access = check();
    h.app.session.lock();
    await expectLater(access.quick(), throwsA(AppError.sessionChanged));
    await expectLater(
      access.passphrase(passphrase),
      throwsA(AppError.sessionChanged),
    );
    await expectLater(access.biometrics(), throwsA(AppError.sessionChanged));
  });

  test('a check from before an unlock stays ended', () async {
    final access = check();
    h.app.session.lock();
    expect(await h.app.session.unlock(passphrase), isTrue);
    await expectLater(access.quick(), throwsA(AppError.sessionChanged));
  });
}
