import 'dart:convert';

import '../../accounts/domain/account.dart';

abstract final class VaultCodec {
  /// Serialize accounts to the JSON document that gets encrypted.
  static String encode(List<Account> accounts) => jsonEncode({
    'version': 1,
    'accounts': accounts.map((a) => a.toJson()).toList(),
  });

  static List<Account> decode(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    if (map['version'] != 1) {
      throw const FormatException('Unknown vault version');
    }
    final list = (map['accounts'] as List).cast<Map<String, dynamic>>();
    final accounts = list.map(Account.fromJson).toList();
    for (final account in accounts) {
      if (account.period < 1 || !const {6, 8}.contains(account.digits)) {
        throw const FormatException('Invalid OTP parameters');
      }
    }
    return accounts;
  }
}
