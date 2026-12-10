import '../../models/app_settings.dart';

/// The auto-lock deadline. It runs while the app is unlocked, from [start] to
/// [stop], and while anything else that holds decrypted data, such as the
/// restore wizard, has a [hold]. Every [touch] moves it on, so it covers
/// idle and background time alike.
class AutoLock {
  AutoLock(this.settings, this.now, this.lock);

  /// How often the app checks the deadline. Timers may stop in the
  /// background, so the app also checks whenever it returns.
  static const checkEvery = Duration(seconds: 1);

  final AppSettings Function() settings;
  final DateTime Function() now;

  /// Locks the app and closes anything that holds decrypted data.
  final void Function() lock;

  DateTime? _deadline;
  var _open = false;
  var _holders = 0;
  var _away = 0;

  /// When the app locks unless something happens first, or null while
  /// nothing is open.
  DateTime? get deadline => _deadline;

  void start() {
    _open = true;
    _restart();
  }

  void stop() {
    _open = false;
    if (_holders == 0) _deadline = null;
  }

  void _restart() => _deadline = now().add(settings().lockAfter);

  /// Keeps the countdown running while something besides the unlocked app
  /// holds decrypted data. Call the returned function when it lets go.
  void Function() hold() {
    _holders++;
    _deadline ??= now().add(settings().lockAfter);
    var held = true;
    return () {
      if (!held) return;
      held = false;
      _holders--;
      if (_holders == 0 && !_open) _deadline = null;
    };
  }

  /// Runs [action], such as a system file picker that covers the app,
  /// without locking when the app is hidden meanwhile. The idle countdown
  /// still applies.
  Future<T> whileAway<T>(Future<T> Function() action) async {
    _away++;
    try {
      return await action();
    } finally {
      _away--;
      touch();
    }
  }

  /// Restarts the countdown after user activity.
  void touch() {
    if (_deadline != null) _restart();
  }

  /// Locks once the deadline has passed, or when the clock was set back past
  /// it. Returns whether it locked.
  bool check() {
    final deadline = _deadline;
    if (deadline == null) return false;
    final left = deadline.difference(now());
    if (left > Duration.zero && left <= settings().lockAfter) return false;
    _fire();
    return true;
  }

  /// The app left the screen. Locks at once when the settings ask for it,
  /// unless [whileAway] covers it.
  void hidden() {
    if (_deadline != null && _away == 0 && settings().lockOnLeave) _fire();
  }

  void _fire() {
    lock();
    // A holder that outlives the lock doesn't lock again and again.
    if (!_open) _deadline = null;
  }
}
