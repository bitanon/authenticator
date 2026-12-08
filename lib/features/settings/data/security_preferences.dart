import 'package:shared_preferences/shared_preferences.dart';

class SecurityPreferences {
  int lockSeconds = 30;
  bool hideCodes = false;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    lockSeconds = prefs.getInt('lock_seconds') ?? 30;
    hideCodes = prefs.getBool('hide_codes') ?? false;
  }

  Future<void> cycleTimeout() async {
    final next = switch (lockSeconds) {
      30 => 60,
      60 => 0,
      _ => 30,
    };
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt('lock_seconds', next)) {
      throw StateError('Cannot save timeout');
    }
    lockSeconds = next;
  }

  Future<void> toggleCodes() async {
    final next = !hideCodes;
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool('hide_codes', next)) {
      throw StateError('Cannot save visibility');
    }
    hideCodes = next;
  }
}
