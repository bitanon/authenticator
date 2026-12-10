import 'dart:convert';
import 'dart:math';

/// [count] copies of [text] damaged the way a corrupted or crafted file
/// might be: cut short, pieces missing, repeated or swapped for junk, and
/// JSON values swapped for values of the wrong type or size. The same
/// [seed] gives the same copies, so a failure can be repeated.
Iterable<String> mutations(String text, {int count = 200, int seed = 1}) sync* {
  final random = Random(seed);
  Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    json = null;
  }
  for (var i = 0; i < count; i++) {
    yield json != null && random.nextBool()
        ? jsonEncode(_swapValue(json, random))
        : _damage(text, random);
  }
}

final _oddValues = <Object?>[
  null,
  true,
  -1,
  0,
  1 << 62,
  -(1 << 62),
  9007199254740993,
  1e308,
  0.5,
  '',
  'x',
  'A' * 5000,
  '\u0000\u202e',
  <Object?>[],
  <String, Object?>{},
  <Object?>[null, 1, 'x'],
];

/// [json] with one value, anywhere in it, swapped for an odd one.
Object? _swapValue(Object? json, Random random) {
  var target = random.nextInt(_count(json));
  final value = _oddValues[random.nextInt(_oddValues.length)];
  Object? walk(Object? node) {
    if (target-- == 0) return value;
    return switch (node) {
      final List<Object?> list => [for (final item in list) walk(item)],
      final Map<String, Object?> map => {
        for (final entry in map.entries) entry.key: walk(entry.value),
      },
      _ => node,
    };
  }

  return walk(json);
}

int _count(Object? node) =>
    1 +
    switch (node) {
      final List<Object?> list => list.fold(
        0,
        (sum, item) => sum + _count(item),
      ),
      final Map<String, Object?> map => map.values.fold(
        0,
        (sum, item) => sum + _count(item),
      ),
      _ => 0,
    };

String _damage(String text, Random random) {
  if (text.isEmpty) return _junk(random);
  final at = random.nextInt(text.length);
  final end = min(text.length, at + 1 + random.nextInt(16));
  return switch (random.nextInt(5)) {
    0 => text.substring(0, at),
    1 => text.replaceRange(at, end, ''),
    2 => text.replaceRange(at, at, _junk(random)),
    3 => text.replaceRange(at, end, _junk(random)),
    _ => text.replaceRange(at, at, text.substring(at, end) * 3),
  };
}

const _junkChars =
    '{}[]",:\\0123456789-+.eE nulltrue%&=?/#AZaz=\u00e9\u20ac\ud83d';

String _junk(Random random) {
  final length = 1 + random.nextInt(8);
  return String.fromCharCodes([
    for (var i = 0; i < length; i++)
      _junkChars.codeUnitAt(random.nextInt(_junkChars.length)),
  ]);
}
