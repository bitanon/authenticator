import 'dart:math' show min;

/// The wait after wrong passphrases, tracked per vault while the app runs,
/// so leaving the unlock screen doesn't reset it. It lasts 1 second after
/// the first wrong passphrase, then twice as long each time, up to [max].
class PassphraseWait {
  PassphraseWait(this.now);

  final DateTime Function() now;

  static const max = Duration(seconds: 32);

  final _failures = <String, ({int count, DateTime until})>{};

  /// How long vault [id] waits before checking another passphrase.
  Duration timeLeft(String id) {
    final failure = _failures[id];
    if (failure == null) return Duration.zero;
    final left = failure.until.difference(now());
    if (left.isNegative) return Duration.zero;
    if (left <= max) return left;
    // The clock was set back. Wait no longer than the longest wait.
    _failures[id] = (count: failure.count, until: now().add(max));
    return max;
  }

  void failed(String id) {
    final count = (_failures[id]?.count ?? 0) + 1;
    final wait = Duration(seconds: 1 << min(count - 1, 5));
    _failures[id] = (count: count, until: now().add(wait));
  }

  void succeeded(String id) => _failures.remove(id);
}
