import 'package:authenticator/features/vault/domain/passphrase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the rule needs length and four kinds of character', () {
    expect(meetsPassphraseRule('Abcdefgh1!'), isTrue);
    expect(meetsPassphraseRule('Abcdefg1!'), isFalse, reason: 'too short');
    expect(meetsPassphraseRule('abcdefgh1!'), isFalse, reason: 'no upper');
    expect(meetsPassphraseRule('ABCDEFGH1!'), isFalse, reason: 'no lower');
    expect(meetsPassphraseRule('Abcdefghi!'), isFalse, reason: 'no digit');
    expect(meetsPassphraseRule('Abcdefghi1'), isFalse, reason: 'no mark');
  });

  test('the rule counts characters, not code units', () {
    expect(meetsPassphraseRule('Ébcdefgh1!'), isTrue);
    expect(meetsPassphraseRule('Aa1😀😀😀😀😀😀😀'), isTrue);
    // Seven characters, though eleven UTF-16 code units.
    expect(meetsPassphraseRule('Aa1😀😀😀😀'), isFalse);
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
