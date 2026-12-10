import 'dart:convert';

import '../../../shared/errors.dart';
import '../../accounts/domain/account.dart';
import '../domain/vault.dart';
import '../domain/vault_data.dart';

/// The JSON documents inside the app's envelope and a backup's: every
/// vault with its record, accounts, deletion records and trash.
abstract final class VaultCodec {
  static const version = 1;

  /// Throws [StateError] when [decode] would refuse the result, so a save
  /// never writes vaults that can't be opened again.
  static String encode(VaultData data) {
    final json = jsonEncode({
      'version': version,
      'vaults': [for (final vault in data.vaults) vaultToJson(vault)],
      'changedAt': data.changedAt?.millisecondsSinceEpoch,
      'backedUpAt': data.backedUpAt?.millisecondsSinceEpoch,
      'reminderDismissedAt': data.reminderDismissedAt?.millisecondsSinceEpoch,
    });
    try {
      decode(json);
    } on AppError {
      throw StateError('The vaults would not open again');
    }
    return json;
  }

  /// Rejects the whole document with [AppError.unsupportedFile] if any part
  /// is malformed, so damaged or forged data never opens partly.
  static VaultData decode(String json) {
    if (parseJson(json) case {
      'version': VaultCodec.version,
      'vaults': final List<Object?> vaults,
      'changedAt': final Object? changedAt,
      'backedUpAt': final Object? backedUpAt,
      'reminderDismissedAt': final Object? dismissedAt,
    }) {
      return VaultData(
        vaults: decodeVaults(vaults),
        changedAt: _optionalTime(changedAt),
        backedUpAt: _optionalTime(backedUpAt),
        reminderDismissedAt: _optionalTime(dismissedAt),
      );
    }
    throw AppError.unsupportedFile;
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

  /// A vault as the app's data and a backup hold it.
  static Map<String, Object?> vaultToJson(Vault vault) => {
    ...vault.record.toJson(),
    'accounts': [
      for (final account in vault.contents.accounts) account.toJson(),
    ],
    'deleted': vault.contents.deleted.toList(),
    'trash': [
      for (final item in vault.contents.trash)
        {
          'account': item.account.toJson(),
          'deletedAt': item.deletedAt.millisecondsSinceEpoch,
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
      'trash': final List<Object?> trash,
    }) {
      final accountIds = <String>{};
      final trashIds = <String>{};
      return Vault(record, (
        accounts: [for (final item in accounts) _account(item, accountIds)],
        deleted: _fingerprints(deleted),
        trash: [for (final item in trash) _trashed(item, trashIds)],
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

  static TrashedAccount _trashed(Object? json, Set<String> ids) {
    if (json
        case {
          'account': final Object? account,
          'deletedAt': final int deletedAt,
        }
        when deletedAt >= 0) {
      if (storedTime(deletedAt) case final time?) {
        return (account: _account(account, ids), deletedAt: time);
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
