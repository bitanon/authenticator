import 'dart:convert';
import 'dart:typed_data';

import 'package:authenticator/features/vault/data/derive_vault_key.dart';
import 'package:authenticator/features/vault/data/vault_crypto.dart';
import 'package:authenticator/features/vault/domain/vault.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:authenticator/shared/key_derivation.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _throws(AppError error) => throwsA(same(error));

void main() {
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  final otherKey = Uint8List.fromList(List.generate(32, (i) => 255 - i));
  final salt = Uint8List.fromList(List.generate(16, (i) => i));
  final header = 'bitanon.1.vault-1.${base64Url.encode(salt)}.';

  test('derives keys with Argon2id as stored vaults expect', () {
    // From argon2-cffi, the reference implementation, with the same settings:
    // m = 64 MiB, t = 3, p = 1 and a 32-byte key.
    final derived = deriveKey(
      vaultKeyRequest('correct horse battery staple', salt),
    );
    expect(
      derived,
      Uint8List.fromList(
        _hex(
          '0d1a3c6523c8f06e4e0af9c515aa5b5448cfebd6838f2d52c3d8b6ef8ddc3c2e',
        ),
      ),
    );
  });

  test('reads a passphrase the same however its accents were typed', () {
    // An e with an acute accent: precomposed, then as e and a combining mark.
    final composed = deriveKey(vaultKeyRequest('Caf\u00e9 au lait 1!', salt));
    final combined = deriveKey(vaultKeyRequest('Cafe\u0301 au lait 1!', salt));
    expect(combined, composed);
  });

  test('opens what it sealed', () {
    final blob = VaultCrypto.seal('{"hello":"world"}', key, salt, 'vault-1');
    expect(blob, startsWith(header));
    expect(VaultCrypto.envelopeId(blob), 'vault-1');
    final opened = VaultCrypto.open(blob, key, expectedId: 'vault-1');
    expect(opened.json, '{"hello":"world"}');
    expect(opened.id, 'vault-1');
    expect(opened.salt, salt);
  });

  test('uses a fresh nonce each time', () {
    final first = VaultCrypto.seal('same', key, salt, 'vault-1');
    expect(VaultCrypto.seal('same', key, salt, 'vault-1'), isNot(first));
  });

  test('refuses a wrong key', () {
    final blob = VaultCrypto.seal('{}', key, salt, 'vault-1');
    expect(
      () => VaultCrypto.open(blob, otherKey),
      _throws(AppError.wrongCredential),
    );
  });

  test('refuses an envelope for another ID', () {
    final blob = VaultCrypto.seal('{}', key, salt, 'vault-1');
    expect(
      () => VaultCrypto.open(blob, key, expectedId: 'vault-2'),
      _throws(AppError.unsupportedFile),
    );
  });

  test('detects a changed header or body', () {
    final blob = VaultCrypto.seal('{"a":1}', key, salt, 'vault-1');
    final moved = blob.replaceFirst('vault-1', 'vault-2');
    expect(
      () => VaultCrypto.open(moved, key),
      _throws(AppError.wrongCredential),
    );
    final at = blob.lastIndexOf('.') + 20;
    final flipped = blob.replaceRange(at, at + 1, blob[at] == 'A' ? 'B' : 'A');
    expect(
      () => VaultCrypto.open(flipped, key),
      _throws(AppError.wrongCredential),
    );
  });

  test('refuses text that is not an envelope', () {
    for (final text in [
      '',
      'hello',
      'bitanon.2.vault-1.${base64Url.encode(salt)}.AAAA',
      'bitanon.1..AAAA',
      'bitanon.1.Vault-1.${base64Url.encode(salt)}.AAAA',
      'bitanon.1.vault-1.short.AAAA',
      '${header}AAAA',
      '$header!!!!',
    ]) {
      expect(
        () => VaultCrypto.envelopeId(text),
        _throws(AppError.unsupportedFile),
        reason: text,
      );
    }
  });

  test('keeps vaults to 8 MiB and full backups to 64 MiB', () {
    final big = 'A' * VaultCrypto.maxVaultLength;
    expect(
      () => VaultCrypto.seal(big, key, salt, 'vault-1'),
      _throws(AppError.tooLarge),
    );
    expect(
      () => VaultCrypto.envelopeId('$header$big'),
      _throws(AppError.tooLarge),
    );
    final bundleHeader = header.replaceFirst('vault-1', allVaultsId);
    expect(VaultCrypto.envelopeId('$bundleHeader$big'), allVaultsId);
  });

  test('seal checks its parameters', () {
    expect(
      () => VaultCrypto.seal('x', key, salt, 'Bad ID'),
      throwsArgumentError,
    );
    expect(
      () => VaultCrypto.seal('x', key.sublist(1), salt, 'vault-1'),
      throwsArgumentError,
    );
    expect(
      () => VaultCrypto.seal('x', key, salt.sublist(1), 'vault-1'),
      throwsArgumentError,
    );
  });

  test('opens with the passphrase that sealed it', () async {
    final fresh = VaultCrypto.newSalt();
    final derived = await VaultCrypto.deriveKey('correct horse', fresh);
    final blob = VaultCrypto.seal('{}', derived, fresh, 'vault-1');
    final opened = await VaultCrypto.openWithCredential(blob, 'correct horse');
    expect(opened.key, derived);
    await expectLater(
      VaultCrypto.openWithCredential(blob, 'wrong horse'),
      _throws(AppError.wrongCredential),
    );
  });
}

List<int> _hex(String text) => [
  for (var i = 0; i < text.length; i += 2)
    int.parse(text.substring(i, i + 2), radix: 16),
];
