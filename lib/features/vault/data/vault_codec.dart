import 'dart:convert';

import '../../../shared/errors.dart';
import '../../accounts/domain/account.dart';

/// An account in a vault's trash. It stays there until it is restored or
/// deleted forever.
typedef TrashedAccount = ({Account account, DateTime deletedAt});

/// What a vault holds: its accounts, the credential fingerprints of
/// accounts deleted from it, and its trash.
typedef VaultPayload = ({
  List<Account> accounts,
  Set<String> deleted,
  List<TrashedAccount> trash,
});

/// The JSON document inside a vault envelope.
abstract final class VaultCodec {
  static const version = 1;

  static const VaultPayload empty = (accounts: [], deleted: {}, trash: []);

  /// Throws [StateError] when [decode] would refuse the result, so a save
  /// never writes a vault that can't be opened again.
  static String encode(VaultPayload payload) {
    final json = jsonEncode({
      'version': version,
      'accounts': [for (final account in payload.accounts) account.toJson()],
      'deleted': payload.deleted.toList(),
      'trash': [
        for (final item in payload.trash)
          {
            'account': item.account.toJson(),
            'deletedAt': item.deletedAt.millisecondsSinceEpoch,
          },
      ],
    });
    try {
      decode(json);
    } on AppError {
      throw StateError('The vault would not open again');
    }
    return json;
  }

  /// Rejects the whole document with [AppError.unsupportedFile] if any part
  /// is malformed, so damaged or forged data never opens partly.
  static VaultPayload decode(String json) {
    final Object? map;
    try {
      map = jsonDecode(json);
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    if (map case {
      'version': VaultCodec.version,
      'accounts': final List<Object?> accounts,
      'deleted': final List<Object?> deleted,
      'trash': final List<Object?> trash,
    }) {
      final ids = <String>{};
      final trashIds = <String>{};
      return (
        accounts: [for (final item in accounts) _account(item, ids)],
        deleted: _fingerprints(deleted),
        trash: [for (final item in trash) _trashed(item, trashIds)],
      );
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
        when deletedAt >= 0 && deletedAt <= 8640000000000000) {
      return (
        account: _account(account, ids),
        deletedAt: DateTime.fromMillisecondsSinceEpoch(deletedAt),
      );
    }
    throw AppError.unsupportedFile;
  }
}
