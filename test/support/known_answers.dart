import 'package:authenticator/features/accounts/domain/account.dart';
import 'package:authenticator/features/vault/domain/vault_data.dart';
import 'package:flutter_test/flutter_test.dart';

// The fixtures in test/fixtures/formats were sealed with Python's
// argon2-cffi and cryptography, not with this app, so a change to the
// formats can't pass by changing both sides at once.
//
// Key: Argon2id of 'correct horse battery staple' with the salt below,
// 64 MiB, 3 passes, 1 lane and 32 bytes. Nonce: bytes 100 to 111. The
// plaintext is compact JSON: a version 1 document holding one vault,
// 'vault-1' called Personal, created at 1700000000000, with one TOTP
// account, Example (alice@example.com), secret JBSWY3DPEHPK3PXP.

const knownPassphrase = 'correct horse battery staple';

/// Bytes 0 to 15.
final List<int> knownSalt = List.generate(16, (i) => i);

final List<int> knownKey = _hex(
  '0d1a3c6523c8f06e4e0af9c515aa5b5448cfebd6838f2d52c3d8b6ef8ddc3c2e',
);

/// Checks [vault] is the one vault the fixtures hold.
void expectKnownVault(Vault vault) {
  expect(vault.record.id, 'vault-1');
  expect(vault.record.name, 'Personal');
  expect(vault.record.createdAt.millisecondsSinceEpoch, 1700000000000);
  expect(vault.record.isArchived, isFalse);
  expect(vault.contents.deleted, isEmpty);
  expect(vault.contents.trash, isEmpty);
  final account = vault.contents.accounts.single;
  expect(account.id, 'a' * 64);
  expect((account.issuer, account.label), ('Example', 'alice@example.com'));
  expect((account.secret, account.kind), ('JBSWY3DPEHPK3PXP', OtpKind.totp));
  expect((account.algorithm, account.digits, account.period), ('SHA-1', 6, 30));
  expect(account.updatedAt, 1700000000000);
}

List<int> _hex(String text) => [
  for (var i = 0; i < text.length; i += 2)
    int.parse(text.substring(i, i + 2), radix: 16),
];
