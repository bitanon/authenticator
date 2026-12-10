import 'package:authenticator/features/settings/domain/app_settings.dart';
import 'package:authenticator/features/vault/application/auto_lock.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

void main() {
  late FakeClock clock;
  late AppSettings settings;
  late int locks;
  late AutoLock autoLock;

  setUp(() {
    clock = FakeClock();
    settings = const AppSettings(lockAfter: Duration(minutes: 1));
    locks = 0;
    autoLock = AutoLock(() => settings, clock.now, () => locks++);
  });

  test('locks once the deadline passes', () {
    autoLock.start();
    expect(autoLock.deadline, clock.now().add(const Duration(minutes: 1)));
    clock.advance(const Duration(seconds: 59));
    expect(autoLock.check(), isFalse);
    clock.advance(const Duration(seconds: 1));
    expect(autoLock.check(), isTrue);
    expect(locks, 1);
  });

  test('activity moves the deadline on, but only while it runs', () {
    autoLock.touch();
    expect(autoLock.deadline, isNull);
    autoLock.start();
    clock.advance(const Duration(seconds: 50));
    autoLock.touch();
    clock.advance(const Duration(seconds: 50));
    expect(autoLock.check(), isFalse);
    autoLock.stop();
    clock.advance(const Duration(hours: 1));
    expect(autoLock.check(), isFalse);
    expect(locks, 0);
  });

  test('locks when the clock is set back past the deadline', () {
    autoLock.start();
    clock.advance(const Duration(hours: -2));
    expect(autoLock.check(), isTrue);
  });

  test('locks on leaving only when the settings ask for it', () {
    autoLock
      ..start()
      ..hidden();
    expect(locks, 0);
    settings = settings.copyWith(lockOnLeave: true);
    autoLock.hidden();
    expect(locks, 1);
  });

  test('runs while a holder keeps decrypted data, with no vault open', () {
    final release = autoLock.hold();
    clock.advance(const Duration(minutes: 1));
    expect(autoLock.check(), isTrue);
    expect(locks, 1);
    // It fired once and stopped, and letting go twice is harmless.
    expect(autoLock.check(), isFalse);
    release();
    release();
    expect(autoLock.deadline, isNull);
  });

  test('a holder letting go stops it only when no vault is open', () {
    autoLock.start();
    autoLock.hold()();
    expect(autoLock.deadline, isNotNull);
    autoLock.stop();
    expect(autoLock.deadline, isNull);
  });

  test(
    'a system picker is not leaving the app, but idle time counts',
    () async {
      settings = settings.copyWith(lockOnLeave: true);
      autoLock.start();
      await autoLock.whileAway(() async {
        autoLock.hidden();
        expect(locks, 0);
        clock.advance(const Duration(minutes: 2));
        expect(autoLock.check(), isTrue);
      });
      expect(locks, 1);
      autoLock.hidden();
      expect(locks, 2);
    },
  );
}
