/// Keeps the two most recently generated codes for one account or draft.
class TotpCache {
  final _codes = <(String, int, int, String, int), String>{};

  String read({
    required String secret,
    required int period,
    required int digits,
    required String algorithm,
    required int counter,
    required String Function() generate,
  }) {
    final key = (secret, period, digits, algorithm, counter);
    final cached = _codes[key];
    if (cached != null) return cached;
    final code = generate();
    if (_codes.length == 2) _codes.remove(_codes.keys.first);
    return _codes[key] = code;
  }
}
