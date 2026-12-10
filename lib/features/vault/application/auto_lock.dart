import '../../settings/domain/app_settings.dart';

/// The open vault's auto-lock deadline. It runs from [start] to [stop] and
/// moves on with every [touch], so it covers idle and background time alike.
class AutoLock {
  AutoLock(this.settings, this.now, this.lock);

  final AppSettings Function() settings;
  final DateTime Function() now;

  /// Locks the open vault.
  final void Function() lock;

  DateTime? _deadline;

  /// When the open vault locks unless something happens first, or null
  /// while no vault is open.
  DateTime? get deadline => _deadline;

  void start() => _deadline = now().add(settings().lockAfter);

  void stop() => _deadline = null;

  /// Restarts the countdown after user activity.
  void touch() {
    if (_deadline != null) start();
  }

  /// Locks once the deadline has passed, or when the clock was set back past
  /// it. Returns whether it locked.
  bool check() {
    final deadline = _deadline;
    if (deadline == null) return false;
    final left = deadline.difference(now());
    if (left > Duration.zero && left <= settings().lockAfter) return false;
    lock();
    return true;
  }

  /// The app left the screen. Locks at once when the settings ask for it.
  void hidden() {
    if (_deadline != null && settings().lockOnLeave) lock();
  }
}
