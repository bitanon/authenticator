import 'code_time.dart';
import 'network_time_io.dart'
    if (dart.library.js_interop) 'network_time_web.dart';

/// Keeps [CodeTime] in step with network time in the background, with no
/// button. It prefers time the system or the app's own server already has,
/// and asks a public server only when there is none: at start, then at most
/// once an hour while the app runs.
/// When nothing answers, the last offset stays.
class TimeSync {
  TimeSync({
    this.system = systemTimeOffset,
    this.remote = remoteTimeOffset,
    this.now = DateTime.now,
  });

  final Future<Duration?> Function() system;
  final Future<Duration?> Function() remote;
  final DateTime Function() now;

  /// The least time between two checks, such as when focus flickers.
  static const minInterval = Duration(minutes: 1);

  /// The least time between two requests to the public server, which sees
  /// the device's address whenever it is asked.
  static const remoteInterval = Duration(hours: 1);

  DateTime? _checkedAt;
  DateTime? _remoteAt;
  var _busy = false;

  /// Measures the offset again, at start and whenever the app returns.
  Future<void> refresh() async {
    if (_busy || !_due(_checkedAt, minInterval)) return;
    _busy = true;
    _checkedAt = now();
    try {
      var offset = await system();
      if (offset == null && _due(_remoteAt, remoteInterval)) {
        _remoteAt = now();
        offset = await remote();
      }
      if (offset != null) CodeTime.adopt(offset, now());
    } finally {
      _busy = false;
    }
  }

  /// Whether [interval] passed since [last]. A clock set back counts too.
  bool _due(DateTime? last, Duration interval) =>
      last == null || now().difference(last).abs() >= interval;
}
