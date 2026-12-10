import 'dart:typed_data';

import 'package:authenticator/models/account_credential.dart';
import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/models/lock_state.dart';
import 'package:authenticator/models/vault_data.dart';
import 'package:authenticator/vault/crypto/vault_crypto.dart';
import 'package:authenticator/vault/storage/backup_bundle.dart';
import 'package:authenticator/vault/storage/vault_codec.dart';
import 'package:authenticator/vault/storage/vault_revision.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/harness.dart';
import '../../support/mutations.dart';

/// Runs [read] on damaged copies of [text]. Each must read or throw an
/// [AppError], never anything else, so damaged or forged data never
/// crashes the app or opens partly.
void _expectOnlyAppErrors(String text, void Function(String copy) read) {
  var i = 0;
  for (final copy in mutations(text, count: 300)) {
    try {
      read(copy);
    } on AppError {
      // Expected for most copies.
    } catch (error) {
      fail('Copy $i threw $error');
    }
    i++;
  }
}

void main() {
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  final salt = Uint8List(VaultCrypto.saltLength);
  final vault = testVault(
    'vault-1',
    name: 'Personal',
    archivedAt: DateTime.utc(2026, 2),
    color: 3,
    accounts: [for (var n = 0; n < 4; n++) testAccount(n)],
    deleted: {accountCredentialFingerprint(testAccount(9))},
    archivedAccounts: [
      (account: testAccount(5), archivedAt: DateTime.utc(2026)),
    ],
  );
  final payload = VaultCodec.encode(
    VaultData(vaults: [vault], changedAt: DateTime.utc(2026, 3)),
  );
  final blob = VaultCrypto.seal(payload, key, salt, VaultCrypto.dataId);

  test('a damaged vault payload opens whole or not at all', () {
    _expectOnlyAppErrors(payload, VaultCodec.decode);
  });

  test('a damaged envelope never opens', () {
    _expectOnlyAppErrors(blob, (copy) {
      if (copy == blob) return;
      VaultCrypto.open(
        copy,
        Uint8List.fromList(key),
        expectedId: VaultCrypto.dataId,
      );
      fail('A damaged envelope opened');
    });
  });

  test('a damaged saved revision loads whole or not at all', () {
    final revision = VaultRevision(
      4,
      lock: const LockState(
        biometric: true,
      ).withWrongTries((count: 2, until: DateTime.utc(2026, 3))),
      data: blob,
    ).encode();
    _expectOnlyAppErrors(revision, VaultRevision.decode);
  });

  test('a damaged backup bundle reads whole or not at all', () {
    final bundle = BackupBundle.encode([vault]);
    _expectOnlyAppErrors(bundle, BackupBundle.decode);
  });
}
