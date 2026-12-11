import 'dart:convert';
import 'dart:typed_data';

import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/utils/kdf/key_derivation.dart';
import 'package:authenticator/vault/crypto/derive_vault_key.dart';
import 'package:authenticator/vault/crypto/vault_crypto.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _throws(AppError error) => throwsA(same(error));

void main() {
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  final otherKey = Uint8List.fromList(List.generate(32, (i) => 255 - i));
  final salt = Uint8List.fromList(List.generate(16, (i) => i));
  final header = 'bitanon.1.vaults.${base64Url.encode(salt)}.';
  const id = VaultCrypto.dataId;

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
    final blob = VaultCrypto.seal('{"hello":"world"}', key, salt, id);
    expect(blob, startsWith(header));
    expect(VaultCrypto.envelopeId(blob), id);
    expect(VaultCrypto.saltOf(blob), salt);
    final opened = VaultCrypto.open(blob, key, expectedId: id);
    expect(opened.json, '{"hello":"world"}');
    expect(opened.salt, salt);
  });

  test('uses a fresh nonce each time', () {
    final first = VaultCrypto.seal('same', key, salt, id);
    expect(VaultCrypto.seal('same', key, salt, id), isNot(first));
  });

  test('refuses a wrong key', () {
    final blob = VaultCrypto.seal('{}', key, salt, id);
    expect(
      () => VaultCrypto.open(blob, otherKey),
      _throws(AppError.wrongCredential),
    );
  });

  test('refuses an envelope of the other kind', () {
    final blob = VaultCrypto.seal('{}', key, salt, id);
    expect(
      () => VaultCrypto.open(blob, key, expectedId: VaultCrypto.backupId),
      _throws(AppError.unsupportedFile),
    );
  });

  test('detects a changed header or body', () {
    final blob = VaultCrypto.seal('{"a":1}', key, salt, id);
    final moved = blob.replaceFirst(id, VaultCrypto.backupId);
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
      'bitanon.0.vaults.${base64Url.encode(salt)}.${'A' * 40}',
      'bitanon.x.vaults.${base64Url.encode(salt)}.${'A' * 40}',
      'bitanon.1..AAAA',
      'bitanon.1.vault-1.${base64Url.encode(salt)}.${'A' * 40}',
      'bitanon.1.Vaults.${base64Url.encode(salt)}.${'A' * 40}',
      'bitanon.1.vaults.short.AAAA',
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

  test('tells a later version of the envelope apart from damage', () async {
    final blob = VaultCrypto.seal('{}', key, salt, id);
    final later = blob.replaceFirst('bitanon.1.', 'bitanon.2.');
    for (final text in [later, 'bitanon.12.anything', 'bitanon.2.']) {
      expect(
        () => VaultCrypto.envelopeId(text),
        _throws(AppError.newerVersion),
        reason: text,
      );
    }
    expect(() => VaultCrypto.saltOf(later), _throws(AppError.newerVersion));
    expect(() => VaultCrypto.open(later, key), _throws(AppError.newerVersion));
    await expectLater(
      VaultCrypto.openWithCredential(later, 'correct horse'),
      _throws(AppError.newerVersion),
    );
  });

  test('keeps envelopes to 64 MiB', () {
    final big = 'A' * VaultCrypto.maxLength;
    expect(
      () => VaultCrypto.seal(big, key, salt, id),
      _throws(AppError.tooLarge),
    );
    expect(
      () => VaultCrypto.envelopeId('$header$big'),
      _throws(AppError.tooLarge),
    );
  });

  test('seal checks its parameters', () {
    expect(
      () => VaultCrypto.seal('x', key, salt, 'vault-1'),
      throwsArgumentError,
    );
    expect(
      () => VaultCrypto.seal('x', key.sublist(1), salt, id),
      throwsArgumentError,
    );
    expect(
      () => VaultCrypto.seal('x', key, salt.sublist(1), id),
      throwsArgumentError,
    );
  });

  test('opens with the passphrase that sealed it', () async {
    final fresh = VaultCrypto.newSalt();
    final derived = await VaultCrypto.deriveKey('correct horse', fresh);
    final blob = VaultCrypto.seal('{}', derived, fresh, id);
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
