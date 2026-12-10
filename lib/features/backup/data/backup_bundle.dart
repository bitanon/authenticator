import 'dart:convert';

import '../../../shared/errors.dart';
import '../../vault/data/vault_crypto.dart';
import '../../vault/domain/vault.dart';

/// A vault in a backup: its record and its own sealed envelope. The vault
/// keeps its own passphrase inside any backup.
class BackupVault {
  const BackupVault({required this.record, required this.blob});

  final VaultRecord record;
  final String blob;
}

/// A full backup: each vault's own envelope with its name, sealed together
/// under the backup password in an envelope with the ID [allVaultsId].
abstract final class BackupBundle {
  static const version = 1;
  static const maxVaults = 128;

  /// Seals [vaults] under [password], then opens the result again with the
  /// same key, so a backup that wouldn't restore is never handed out.
  static Future<String> seal(List<BackupVault> vaults, String password) async {
    final json = encode(vaults);
    final salt = VaultCrypto.newSalt();
    final key = await VaultCrypto.deriveKey(password, salt);
    try {
      final text = VaultCrypto.seal(json, key, salt, allVaultsId);
      decode(VaultCrypto.open(text, key, expectedId: allVaultsId).json);
      return text;
    } finally {
      key.fillRange(0, key.length, 0);
    }
  }

  /// The vaults in a full backup. Throws [AppError.wrongCredential] when
  /// [password] is wrong.
  static Future<List<BackupVault>> open(String text, String password) async {
    final opened = await VaultCrypto.openWithCredential(
      text,
      password,
      expectedId: allVaultsId,
    );
    opened.key.fillRange(0, opened.key.length, 0);
    return decode(opened.json);
  }

  static String encode(List<BackupVault> vaults) {
    if (vaults.length > maxVaults) throw AppError.tooLarge;
    return jsonEncode({
      'version': version,
      'vaults': [
        for (final vault in vaults)
          {
            'id': vault.record.id,
            'name': vault.record.name,
            'createdAt': vault.record.createdAt.millisecondsSinceEpoch,
            'blob': vault.blob,
          },
      ],
    });
  }

  /// Throws [AppError.unsupportedFile] unless every vault is well formed,
  /// appears once and its envelope carries its own ID.
  static List<BackupVault> decode(String json) {
    final Object? map;
    try {
      map = jsonDecode(json);
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    if (map
        case {
          'version': BackupBundle.version,
          'vaults': final List<Object?> list,
        }
        when list.length <= maxVaults) {
      final ids = <String>{};
      return [for (final item in list) _vault(item, ids)];
    }
    throw AppError.unsupportedFile;
  }

  static BackupVault _vault(Object? json, Set<String> ids) {
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'createdAt': final int createdAt,
          'blob': final String blob,
        }
        when isValidVaultId(id) && createdAt.abs() <= 8640000000000000) {
      if (!ids.add(id) || VaultCrypto.envelopeId(blob) != id) {
        throw AppError.unsupportedFile;
      }
      return BackupVault(
        record: VaultRecord(
          id: id,
          name: name,
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
        ),
        blob: blob,
      );
    }
    throw AppError.unsupportedFile;
  }
}
