import 'dart:convert';

import '../../models/account.dart';
import '../../models/app_error.dart';
import '../../models/vault_data.dart';
import '../../models/vault_record.dart';

/// The JSON documents inside the app's envelope and a backup's: every
/// vault with its record, accounts, deletion records and archived accounts.
abstract final class VaultCodec {
  static const version = 1;

  /// Throws [StateError] when [decode] would refuse the result, so a save
  /// never writes vaults that can't be opened again.
  static String encode(VaultData data) {
    final json = jsonEncode({
      'version': version,
      'vaults': [for (final vault in data.vaults) vaultToJson(vault)],
      'changedAt': data.changedAt?.millisecondsSinceEpoch,
    });
    try {
      decode(json);
    } on AppError {
      throw StateError('The vaults would not open again');
    }
    return json;
  }

  /// Rejects the whole document with [AppError.unsupportedFile] if any part
  /// is malformed, so damaged or forged data never opens partly, or with
  /// [AppError.newerVersion] when a later version wrote it.
  static VaultData decode(String json) {
    final parsed = parseJson(json);
    if (parsed case {
      'version': VaultCodec.version,
      'vaults': final List<Object?> vaults,
      'changedAt': final Object? changedAt,
    }) {
      return VaultData(
        vaults: decodeVaults(vaults),
        changedAt: _optionalTime(changedAt),
      );
    }
    throw refusal(parsed, version);
  }

  /// [json] parsed, or [AppError.unsupportedFile] when it isn't JSON. The
  /// stored revision and backups read their JSON with it too.
  static Object? parseJson(String json) {
    try {
      return jsonDecode(json);
    } on FormatException {
      throw AppError.unsupportedFile;
    }
  }

  /// Why a parsed document that isn't version [known] was refused:
  /// [AppError.newerVersion] when it names a later version, so an older
  /// build never takes it for damage, otherwise [AppError.unsupportedFile].
  static AppError refusal(Object? json, int known) => switch (json) {
    {'version': final int version} when version > known =>
      AppError.newerVersion,
    _ => AppError.unsupportedFile,
  };

  /// A vault as the app's data and a backup hold it.
  static Map<String, Object?> vaultToJson(Vault vault) => {
    ...vault.record.toJson(),
    'accounts': [
      for (final account in vault.contents.accounts) account.toJson(),
    ],
    'deleted': vault.contents.deleted.toList(),
    'archived': [
      for (final item in vault.contents.archived)
        {
          'account': item.account.toJson(),
          'archivedAt': item.archivedAt.millisecondsSinceEpoch,
        },
    ],
  };

  /// Reads a list of vaults. Throws [AppError.unsupportedFile] unless every
  /// vault is well formed and its ID appears once.
  static List<Vault> decodeVaults(List<Object?> list) {
    if (list.length > VaultData.maxVaults) throw AppError.unsupportedFile;
    final ids = <String>{};
    return [for (final item in list) _vault(item, ids)];
  }

  static Vault _vault(Object? json, Set<String> ids) {
    final record = VaultRecord.fromJson(json);
    if (record == null || !ids.add(record.id)) throw AppError.unsupportedFile;
    if (json case {
      'accounts': final List<Object?> accounts,
      'deleted': final List<Object?> deleted,
      'archived': final List<Object?> archived,
    }) {
      final accountIds = <String>{};
      final archivedIds = <String>{};
      return Vault(record, (
        accounts: [for (final item in accounts) _account(item, accountIds)],
        deleted: _fingerprints(deleted),
        archived: [
          for (final item in archived) _archivedItem(item, archivedIds),
        ],
      ));
    }
    throw AppError.unsupportedFile;
  }

  /// An account in use, with an ID not seen before in [ids].
  static Account _account(Object? json, Set<String> ids) {
    final account = Account.tryFromJson(json);
    if (account == null || !account.isUsable || !ids.add(account.id)) {
      throw AppError.unsupportedFile;
    }
    return account;
  }

  static Set<String> _fingerprints(List<Object?> values) {
    final result = <String>{};
    for (final value in values) {
      if (value is! String || !isAccountId(value) || !result.add(value)) {
        throw AppError.unsupportedFile;
      }
    }
    return result;
  }

  static ArchivedAccount _archivedItem(Object? json, Set<String> ids) {
    if (json
        case {
          'account': final Object? account,
          'archivedAt': final int archivedAt,
        }
        when archivedAt >= 0) {
      if (storedTime(archivedAt) case final time?) {
        return (account: _account(account, ids), archivedAt: time);
      }
    }
    throw AppError.unsupportedFile;
  }

  /// A time that may be missing. Anything else throws.
  static DateTime? _optionalTime(Object? value) {
    if (value == null) return null;
    return storedTime(value) ?? (throw AppError.unsupportedFile);
  }
}
