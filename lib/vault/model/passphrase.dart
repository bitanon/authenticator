import 'dart:math' show log, ln2;

/// Shortest passphrase accepted for a new vault, in characters.
const int minPassphraseLength = 8;

/// The rule, for messages. Forms show it as [passphraseChecks].
const String passphraseRule =
    'Use at least $minPassphraseLength characters with a letter, a number '
    'and a symbol.';

/// Why a new passphrase that matches the current one is refused.
const String samePassphrase =
    'The new passphrase is the same as the current one. Choose another.';

final _letter = RegExp(r'\p{L}', unicode: true);
final _upper = RegExp(r'\p{Lu}', unicode: true);
final _lower = RegExp(r'\p{Ll}', unicode: true);
final _digit = RegExp(r'\p{Nd}', unicode: true);
final _punctuation = RegExp(r'[\p{P}\p{S}]', unicode: true);

/// Each part of the rule, with whether [value] meets it, for a checklist
/// that ticks as the passphrase is typed. A letter is one of any case or
/// script. A symbol is any punctuation mark or symbol, emoji included.
List<(String, bool)> passphraseChecks(String value) => [
  (
    '$minPassphraseLength or more characters',
    value.runes.length >= minPassphraseLength,
  ),
  ('Letter', _letter.hasMatch(value)),
  ('Number', _digit.hasMatch(value)),
  ('Symbol', _punctuation.hasMatch(value)),
];

/// Whether [value] may protect a new vault. A vault keeps opening with
/// whatever passphrase sealed it.
bool meetsPassphraseRule(String value) =>
    passphraseChecks(value).every((check) => check.$2);

enum PassphraseStrength { weak, fair, strong }

/// A rough guess at how hard [value] is to guess. It only advises: the rule
/// decides what is accepted.
///
/// Each character adds the bits of the character classes in use. Common
/// passwords, keyboard rows and years count as one guess each, and repeats
/// or runs such as "aaaa" or "1234" add little.
PassphraseStrength passphraseStrength(String value) {
  final bits = _guessBits(value);
  if (bits >= 80) return PassphraseStrength.strong;
  if (bits >= 50) return PassphraseStrength.fair;
  return PassphraseStrength.weak;
}

const _common = [
  'password',
  'qwertyuiop',
  'qwerty',
  'azerty',
  'asdfgh',
  'zxcvbn',
  'letmein',
  'welcome',
  'iloveyou',
  'admin',
  'login',
  'secret',
  'monkey',
  'dragon',
  'master',
  'shadow',
  'sunshine',
  'princess',
  'football',
  'baseball',
  'superman',
  'trustno',
  'summer',
  'winter',
  'spring',
  'autumn',
  'hello',
  'bitanon',
  'abc123',
  '123456',
];

final _year = RegExp(r'(19|20)\d\d');

/// Look-alike swaps, so "P@ssw0rd" still reads as a common password.
const _swaps = {'0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't'};

double _guessBits(String value) {
  var rest = value.toLowerCase();
  var plain = rest
      .split('')
      .map((c) => _swaps[c] ?? (c == '@' ? 'a' : (c == r'$' ? 's' : c)))
      .join();
  var bits = 0.0;
  for (final word in _common) {
    for (var at = plain.indexOf(word); at >= 0; at = plain.indexOf(word)) {
      plain = plain.replaceRange(at, at + word.length, '');
      rest = rest.replaceRange(at, at + word.length, '');
      bits += 10;
    }
  }
  final years = _year.allMatches(rest).length;
  rest = rest.replaceAll(_year, '');
  bits += years * 7;
  final chars = rest.runes.toList();
  var length = 0.0;
  for (var i = 0; i < chars.length; i++) {
    final step = i == 0 ? 99 : (chars[i] - chars[i - 1]).abs();
    length += step <= 1 ? 0.25 : 1;
  }
  return bits + length * log(_poolSize(value)) / ln2;
}

int _poolSize(String value) {
  var size = 0;
  if (_lower.hasMatch(value)) size += 26;
  if (_upper.hasMatch(value)) size += 26;
  if (size == 0 && _letter.hasMatch(value)) size = 26;
  if (_digit.hasMatch(value)) size += 10;
  if (_punctuation.hasMatch(value) || value.contains(' ')) size += 33;
  return size == 0 ? 26 : size;
}
