import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../vault/data/vault_crypto.dart';
import '../../vault/domain/vault.dart';
import 'backup_file.dart';

/// An AES-256 encrypted ZIP of standalone vault files and their catalog
/// metadata. Entries are stored uncompressed under numbered names.
abstract final class BackupZip {
  static const _manifest = 'vaults.json';
  static const _version = 2;

  /// WinZip AES entries declare this method and carry a salt, a password
  /// check and an authentication code around the stored data.
  static const _aesMethod = 99;
  static const _aes256Overhead = 28;

  static const maxVaults = 128;

  static Uint8List encode(List<BackupVault> vaults, String password) {
    if (vaults.length > maxVaults) {
      throw const FormatException('Too many vaults');
    }
    final archive = Archive();
    final metadata = <Map<String, dynamic>>[];
    var totalBytes = 0;
    for (final (index, vault) in vaults.indexed) {
      totalBytes += vault.blob.length;
      if (vault.blob.length > BackupFile.maxVaultBytes ||
          totalBytes > BackupFile.maxZipBytes) {
        throw const FormatException('Backup is too large');
      }
      final file = 'vault-${index + 1}.${BackupFile.singleVaultExtension}';
      archive.add(_entry(file, vault.blob));
      metadata.add({...vault.record.toJson(), 'file': file});
    }
    archive.add(
      _entry(
        _manifest,
        jsonEncode({'version': _version, 'vaults': metadata}),
      ),
    );
    final bytes = ZipEncoder(password: password).encodeBytes(archive);
    if (bytes.length > BackupFile.maxZipBytes) {
      throw const FormatException('Backup is too large');
    }
    return bytes;
  }

  static ArchiveFile _entry(String name, String content) =>
      ArchiveFile.string(name, content)..compression = CompressionType.none;

  /// Throws when [password] is wrong or any entry is not a stored AES-256
  /// entry listed in the manifest.
  static List<BackupVault> decode(Uint8List bytes, String password) {
    if (bytes.length > BackupFile.maxZipBytes) {
      throw const FormatException('Backup is too large');
    }
    final directory = ZipDirectory()
      ..read(InputMemoryStream(bytes), password: password, verify: true);
    final files = <String, ZipFile>{};
    var totalSize = 0;
    if (directory.fileHeaders.length > maxVaults + 1) {
      throw const FormatException('Too many vaults');
    }
    for (final header in directory.fileHeaders) {
      final file = header.file!;
      if ((file.flags & 1) == 0 ||
          header.compressionMethod != _aesMethod ||
          !_isAes256Stored(file.extraField) ||
          file.compressedSize != file.uncompressedSize + _aes256Overhead ||
          file.compressionMethod != CompressionType.none ||
          file.uncompressedSize < 0 ||
          file.uncompressedSize > BackupFile.maxVaultBytes ||
          file.uncompressedSize > bytes.length - totalSize ||
          files.containsKey(file.filename)) {
        throw const FormatException('Invalid backup ZIP entry');
      }
      totalSize += file.uncompressedSize;
      files[file.filename] = file;
    }

    final manifest = jsonDecode(_read(files.remove(_manifest)));
    if (manifest is! Map<String, dynamic> || manifest['version'] != _version) {
      throw const FormatException('Invalid backup ZIP manifest');
    }
    final entries = manifest['vaults'];
    if (entries is! List || entries.length != files.length) {
      throw const FormatException('Invalid backup ZIP vault list');
    }

    final ids = <String>{};
    return [
      for (final entry in entries) _readVault(entry, files, ids),
    ];
  }

  static bool _isAes256Stored(Uint8List? extra) {
    if (extra == null) return false;
    final data = ByteData.sublistView(extra);
    var offset = 0;
    var found = false;
    while (offset + 4 <= extra.length) {
      final id = data.getUint16(offset, Endian.little);
      final size = data.getUint16(offset + 2, Endian.little);
      final start = offset + 4;
      if (start + size > extra.length) return false;
      if (id == 0x9901) {
        if (found ||
            size != 7 ||
            extra[start + 2] != 65 ||
            extra[start + 3] != 69 ||
            extra[start + 4] != 3 ||
            data.getUint16(start + 5, Endian.little) != 0) {
          return false;
        }
        found = true;
      }
      offset = start + size;
    }
    return found && offset == extra.length;
  }

  static BackupVault _readVault(
    Object? entry,
    Map<String, ZipFile> files,
    Set<String> ids,
  ) {
    if (entry is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup ZIP vault');
    }
    final record = VaultRecord.fromJson(entry);
    final name = entry['file'];
    if (record == null ||
        !ids.add(record.id) ||
        name is! String ||
        !name.endsWith('.${BackupFile.singleVaultExtension}')) {
      throw const FormatException('Invalid backup ZIP vault');
    }
    final blob = _read(files.remove(name));
    if (VaultCrypto.envelopeId(blob) != record.id) {
      throw const FormatException('Vault identity mismatch');
    }
    return BackupVault(record: record, blob: blob);
  }

  static String _read(ZipFile? file) {
    if (file == null) throw const FormatException('Missing backup ZIP entry');
    final output = OutputMemoryStream();
    file
      ..verify = true
      ..throwOnError = true
      ..decompress(output);
    return utf8.decode(output.getBytes());
  }
}

/// A vault's metadata with its encrypted envelope.
class BackupVault {
  final VaultRecord record;
  final String blob;

  const BackupVault({required this.record, required this.blob});
}
