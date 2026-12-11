import 'dart:convert';
import 'dart:typed_data';

import '../../models/app_error.dart';
import '../../models/vault_data.dart';
import '../crypto/vault_crypto.dart';
import 'vault_codec.dart';

/// A backup: every vault, archived ones included, sealed under the app's
/// key and salt in an envelope with the ID [VaultCrypto.backupId]. It opens
/// with the passphrase the app had when it was saved.
abstract final class BackupBundle {
  static const version = 1;

  /// Seals [vaults] under [key] and [salt], then opens the result again, so
  /// a backup that wouldn't restore is never handed out.
  static String seal(List<Vault> vaults, Uint8List key, Uint8List salt) {
    final text = VaultCrypto.seal(
      encode(vaults),
      key,
      salt,
      VaultCrypto.backupId,
    );
    decode(VaultCrypto.open(text, key, expectedId: VaultCrypto.backupId).json);
    return text;
  }

  static String encode(List<Vault> vaults) {
    if (vaults.length > VaultData.maxVaults) throw AppError.tooLarge;
    return jsonEncode({
      'version': version,
      'vaults': [for (final vault in vaults) VaultCodec.vaultToJson(vault)],
    });
  }

  /// Throws [AppError.unsupportedFile] unless every vault is well formed
  /// and appears once, or [AppError.newerVersion] when a later version
  /// saved the backup.
  static List<Vault> decode(String json) {
    final parsed = VaultCodec.parseJson(json);
    if (parsed case {
      'version': BackupBundle.version,
      'vaults': final List<Object?> list,
    }) {
      return VaultCodec.decodeVaults(list);
    }
    throw VaultCodec.refusal(parsed, version);
  }
}
