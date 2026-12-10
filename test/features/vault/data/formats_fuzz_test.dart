import 'dart:typed_data';

import 'package:authenticator/features/accounts/domain/account_merge.dart';
import 'package:authenticator/features/backup/data/backup_bundle.dart';
import 'package:authenticator/features/vault/data/vault_codec.dart';
import 'package:authenticator/features/vault/data/vault_crypto.dart';
import 'package:authenticator/features/vault/data/vault_storage.dart';
import 'package:authenticator/features/vault/domain/lock_state.dart';
import 'package:authenticator/features/vault/domain/vault.dart';
import 'package:authenticator/features/vault/domain/vault_data.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/harness.dart';
import '../../../support/mutations.dart';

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
  final vault = Vault(
    VaultRecord(
      id: 'vault-1',
      name: 'Personal',
      createdAt: DateTime.utc(2026),
      archivedAt: DateTime.utc(2026, 2),
      color: 3,
    ),
    (
      accounts: [for (var n = 0; n < 4; n++) testAccount(n)],
      deleted: {accountCredentialFingerprint(testAccount(9))},
      trash: [(account: testAccount(5), deletedAt: DateTime.utc(2026))],
    ),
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
