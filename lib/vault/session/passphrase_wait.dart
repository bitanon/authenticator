import 'dart:math' show min;

import '../../models/lock_state.dart';

/// The wait after wrong passphrases. It lasts 1 second after the first
/// wrong passphrase, then twice as long each time, up to [max]. The app
/// keeps its [WrongTries] in its lock state, so leaving the unlock screen or
/// restarting the app doesn't reset it.
abstract final class PassphraseWait {
  static const max = Duration(seconds: 32);

  /// How long the app with [tries] waits at [now] before checking another
  /// passphrase. Past [max] only when the clock was set back.
  static Duration timeLeft(WrongTries? tries, DateTime now) {
    if (tries == null) return Duration.zero;
    final left = tries.until.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// [tries] after one more wrong passphrase at [now].
  static WrongTries failed(WrongTries? tries, DateTime now) {
    final count = (tries?.count ?? 0) + 1;
    return (
      count: count,
      until: now.add(Duration(seconds: 1 << min(count - 1, 5))),
    );
  }
}
