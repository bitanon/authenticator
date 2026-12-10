import 'package:authenticator/features/vault/application/passphrase_wait.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';

void main() {
  late FakeClock clock;
  late PassphraseWait wait;

  setUp(() {
    clock = FakeClock();
    wait = PassphraseWait(clock.now);
  });

  test('doubles after each wrong passphrase, up to 32 seconds', () {
    final waits = <int>[];
    for (var i = 0; i < 8; i++) {
      wait.failed('a');
      waits.add(wait.timeLeft('a').inSeconds);
    }
    expect(waits, [1, 2, 4, 8, 16, 32, 32, 32]);
  });

  test('counts down with the clock and ends at zero', () {
    wait
      ..failed('a')
      ..failed('a');
    clock.advance(const Duration(milliseconds: 1500));
    expect(wait.timeLeft('a'), const Duration(milliseconds: 500));
    clock.advance(const Duration(seconds: 1));
    expect(wait.timeLeft('a'), Duration.zero);
  });

  test('is kept per vault, and a right passphrase clears it', () {
    wait.failed('a');
    expect(wait.timeLeft('b'), Duration.zero);
    wait.succeeded('a');
    expect(wait.timeLeft('a'), Duration.zero);
    wait.failed('a');
    expect(wait.timeLeft('a'), const Duration(seconds: 1));
  });

  test('never waits longer than the longest wait when the clock goes back', () {
    wait.failed('a');
    clock.advance(const Duration(hours: -5));
    expect(wait.timeLeft('a'), PassphraseWait.max);
    clock.advance(PassphraseWait.max);
    expect(wait.timeLeft('a'), Duration.zero);
  });
}
