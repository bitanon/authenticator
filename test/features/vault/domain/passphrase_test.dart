import 'package:authenticator/features/vault/domain/passphrase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the checklist ticks each part of the rule', () {
    List<bool> ticked(String value) => [
      for (final (_, met) in passphraseChecks(value)) met,
    ];
    expect(ticked(''), [false, false, false, false]);
    expect(ticked('abc'), [false, true, false, false]);
    expect(ticked('abc1'), [false, true, true, false]);
    expect(ticked('abcdef1!'), [true, true, true, true]);
    expect(ticked('a1\u{1F600}'), [false, true, true, true]);
  });

  test('the rule needs 8 characters with a letter, number and symbol', () {
    expect(meetsPassphraseRule('abcdef1!'), isTrue);
    expect(meetsPassphraseRule('ABCDEF1!'), isTrue, reason: 'any case');
    expect(
      meetsPassphraseRule('\u5bc6\u7801\u5bc6\u7801\u5bc6\u78011!'),
      isTrue,
    );
    expect(meetsPassphraseRule('abcde1!'), isFalse, reason: 'too short');
    expect(meetsPassphraseRule('1234567!'), isFalse, reason: 'no letter');
    expect(meetsPassphraseRule('abcdefg!'), isFalse, reason: 'no digit');
    expect(meetsPassphraseRule('abcdefg1'), isFalse, reason: 'no symbol');
  });

  test('the rule counts characters, not code units', () {
    expect(meetsPassphraseRule('Ébcdefgh1!'), isTrue);
    expect(meetsPassphraseRule('a1😀😀😀😀😀😀'), isTrue);
    // Seven characters, though twelve UTF-16 code units.
    expect(meetsPassphraseRule('a1😀😀😀😀😀'), isFalse);
  });

  test('strength rates common words, runs and repeats low', () {
    for (final weak in [
      'Password1!',
      'P@ssw0rd2024!',
      'qwertyuiop',
      'aaaaaaaaaaaaaaaa',
      'Abcdefgh1!',
    ]) {
      expect(passphraseStrength(weak), PassphraseStrength.weak, reason: weak);
    }
  });

  test('strength grows with length and variety', () {
    expect(passphraseStrength('Blue-Cact7'), PassphraseStrength.fair);
    expect(
      passphraseStrength('correct horse battery staple'),
      PassphraseStrength.strong,
    );
  });
}
