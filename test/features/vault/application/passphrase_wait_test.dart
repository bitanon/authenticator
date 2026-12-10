import 'package:authenticator/features/vault/application/passphrase_wait.dart';
import 'package:authenticator/features/vault/domain/lock_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2026, 3, 1, 9);

  test('doubles after each wrong passphrase, up to 32 seconds', () {
    final waits = <int>[];
    WrongTries? tries;
    for (var i = 0; i < 8; i++) {
      tries = PassphraseWait.failed(tries, start);
      waits.add(PassphraseWait.timeLeft(tries, start).inSeconds);
    }
    expect(waits, [1, 2, 4, 8, 16, 32, 32, 32]);
  });

  test('counts down with the clock and ends at zero', () {
    final tries = PassphraseWait.failed(
      PassphraseWait.failed(null, start),
      start,
    );
    final later = start.add(const Duration(milliseconds: 1500));
    expect(
      PassphraseWait.timeLeft(tries, later),
      const Duration(milliseconds: 500),
    );
    expect(
      PassphraseWait.timeLeft(tries, later.add(const Duration(seconds: 1))),
      Duration.zero,
    );
  });

  test('no tries means no wait', () {
    expect(PassphraseWait.timeLeft(null, start), Duration.zero);
  });
}
