import 'package:authenticator/models/vault_record.dart';
import 'package:authenticator/vault/rules/vault_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('new IDs are valid and unique', () {
    final ids = {for (var i = 0; i < 200; i++) newVaultId()};
    expect(ids, hasLength(200));
    expect(ids.every(isValidVaultId), isTrue);
  });

  group('names', () {
    test('validateVaultName explains what is wrong', () {
      expect(validateVaultName('  '), 'Enter a name');
      expect(validateVaultName('x' * 41), 'Use 40 characters or fewer');
      expect(validateVaultName('a\u0001b'), 'Remove special characters');
      expect(
        validateVaultName(' work ', existing: ['Work']),
        'That name is already in use',
      );
      expect(validateVaultName('Home', existing: ['Work']), isNull);
    });

    test('uniqueVaultName counts up and stays within the limit', () {
      expect(uniqueVaultName('Work', ['Home']), 'Work');
      expect(uniqueVaultName('Work', ['work', 'Work 2']), 'Work 3');
      final long = 'x' * 40;
      expect(uniqueVaultName(long, [long]), '${'x' * 38} 2');
    });

    test('sanitizedVaultName never gives an empty or taken name', () {
      expect(sanitizedVaultName(' \n '), defaultVaultName);
      expect(sanitizedVaultName('', existing: ['Personal']), 'Personal 2');
      expect(sanitizedVaultName('My\tVault'), 'My Vault');
      expect(sanitizedVaultName('y' * 50), 'y' * 40);
    });
  });
}
