import 'dart:convert';

import 'package:hashlib/hashlib.dart' show sha256;
import 'package:material_ui/material_ui.dart';

import 'totp.dart';

/// A single TOTP account in the vault.
@immutable
class Account {
  final String id;
  final String issuer;
  final String label;
  final String secret;
  final String logo;
  final Color color;
  final int period;
  final int digits;
  final String algorithm;

  /// When this account was last created or edited (epoch millis). Used to keep
  /// the newest copy when two vaults are merged.
  final int updatedAt;

  const Account({
    required this.id,
    required this.issuer,
    required this.label,
    required this.secret,
    required this.logo,
    required this.color,
    this.period = 30,
    this.digits = 6,
    this.algorithm = 'SHA-1',
    this.updatedAt = 0,
  });

  Account copyWith({
    String? id,
    String? issuer,
    String? label,
    int? updatedAt,
  }) {
    return Account(
      id: id ?? this.id,
      issuer: issuer ?? this.issuer,
      label: label ?? this.label,
      secret: secret,
      logo: logo,
      color: color,
      period: period,
      digits: digits,
      algorithm: algorithm,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'issuer': issuer,
    'label': label,
    'secret': secret,
    'logo': logo,
    'color': color.toARGB32(),
    'period': period,
    'digits': digits,
    'algorithm': algorithm,
    'updatedAt': updatedAt,
  };

  /// Reads a stored account. Returns null unless every field is present with
  /// the expected type.
  static Account? tryFromJson(Object? json) => switch (json) {
    {
      'id': final String id,
      'issuer': final String issuer,
      'label': final String label,
      'secret': final String secret,
      'logo': final String logo,
      'color': final int color,
      'period': final int period,
      'digits': final int digits,
      'algorithm': final String algorithm,
      'updatedAt': final int updatedAt,
    } =>
      Account(
        id: id,
        issuer: issuer,
        label: label,
        secret: secret,
        logo: logo,
        color: Color(color),
        period: period,
        digits: digits,
        algorithm: algorithm,
        updatedAt: updatedAt,
      ),
    _ => null,
  };
}

/// Account IDs are the SHA-256 of the setup QR content, so scanning the same
/// code twice yields the same account.
String accountIdFromQr(String content) => sha256.string(content, utf8).hex();

final _accountId = RegExp(r'^[0-9a-f]{64}$');

bool isAccountId(String id) => _accountId.hasMatch(id);

/// The [items] not already in [accounts], matched by ID or by issuer and
/// secret. Repeats within [items] are listed once.
List<Account> newAccounts(List<Account> accounts, List<Account> items) {
  final ids = {for (final account in accounts) account.id};
  final seen = {for (final a in accounts) (a.issuer, a.secret)};
  return [
    for (final item in items)
      if (!ids.contains(item.id) &&
          seen.add((item.issuer, item.secret)) &&
          ids.add(item.id))
        item,
  ];
}

List<Account> filterAccounts(
  List<Account> accounts,
  String query, {
  required bool ascending,
}) {
  final s = query.trim().toLowerCase();
  final base = s.isEmpty
      ? List<Account>.of(accounts)
      : accounts
            .where((a) => '${a.issuer} ${a.label}'.toLowerCase().contains(s))
            .toList();
  base.sort((a, b) => a.issuer.toLowerCase().compareTo(b.issuer.toLowerCase()));
  if (!ascending) {
    return base.reversed.toList();
  }
  return base;
}

typedef _Credential = (String secret, String algorithm, int digits, int period);

/// Merges [incoming] into [local] for a vault merge or a backup restore.
///
/// Accounts match by ID. The newer edit wins and a tie keeps the local copy.
/// The same ID with different TOTP credentials is rejected. An incoming
/// account whose credential unambiguously belongs to a local account under
/// another ID is reported through [onDuplicate] and left out. Everything else
/// is added.
List<Account> mergeVaultAccounts(
  List<Account> local,
  List<Account> incoming, {
  void Function(Account duplicate)? onDuplicate,
}) {
  final byId = _latestById(local);
  final incomingById = _latestById(incoming);
  final localCredentials = _uniqueCredentials(byId.values);
  final incomingCredentials = _uniqueCredentials(incomingById.values);

  for (final item in incomingById.values) {
    final key = _credential(item);
    final existing = byId[item.id];
    if (existing != null) {
      if (key != _credential(existing)) {
        throw const FormatException('Conflicting account credentials');
      }
      if (item.updatedAt > existing.updatedAt) byId[item.id] = item;
      continue;
    }
    final twin = localCredentials[key];
    if (twin != null &&
        incomingCredentials[key] != null &&
        !incomingById.containsKey(twin.id)) {
      onDuplicate?.call(item);
      continue;
    }
    byId[item.id] = item;
  }
  return byId.values.toList();
}

/// Identifies an account by its TOTP credential alone, independent of its ID
/// and display names. Vaults record these for deleted accounts.
String accountCredentialFingerprint(Account account) {
  final value = _credential(account);
  return sha256
      .string(jsonEncode([value?.$1, value?.$2, value?.$3, value?.$4]), utf8)
      .hex();
}

Map<String, Account> _latestById(List<Account> accounts) {
  final result = <String, Account>{};
  for (final item in accounts) {
    final previous = result[item.id];
    if (previous == null || item.updatedAt > previous.updatedAt) {
      result[item.id] = item;
    }
  }
  return result;
}

/// Maps each credential to its account, or to null when several share it.
Map<_Credential, Account?> _uniqueCredentials(Iterable<Account> accounts) {
  final result = <_Credential, Account?>{};
  for (final item in accounts) {
    final key = _credential(item);
    if (key != null) result[key] = result.containsKey(key) ? null : item;
  }
  return result;
}

_Credential? _credential(Account account) {
  final secret = Totp.decodeSecret(account.secret);
  if (secret == null) return null;
  return (
    base64Encode(secret),
    account.algorithm,
    account.digits,
    account.period,
  );
}
