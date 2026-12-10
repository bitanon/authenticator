import 'dart:convert';
import 'dart:math' show max;

import 'package:hashlib/hashlib.dart' show sha256;

import '../../shared/errors.dart';
import 'account.dart';
import 'otp_rules.dart';

typedef _Credential = (
  OtpKind kind,
  String secret,
  String algorithm,
  int digits,
  int period,
);

/// Identifies an account by its credential alone: the kind, the secret, the
/// algorithm, the digits and, for time-based kinds, the period. Names, the
/// counter and the pin are left out, so renaming, pinning or advancing a
/// counter never makes an account look new. Vaults record these for deleted
/// accounts.
String accountCredentialFingerprint(Account account) {
  final value = _credential(account);
  return sha256
      .string(
        jsonEncode([
          value?.$1.name,
          value?.$2,
          value?.$3,
          value?.$4,
          value?.$5,
        ]),
        utf8,
      )
      .hex();
}

/// The [items] not already in [accounts], matched by ID or by credential.
/// Repeats within [items] are listed once.
List<Account> newAccounts(List<Account> accounts, List<Account> items) {
  final ids = {for (final account in accounts) account.id};
  final seen = {for (final account in accounts) _credential(account)};
  return [
    for (final item in items)
      if (!ids.contains(item.id) &&
          seen.add(_credential(item)) &&
          ids.add(item.id))
        item,
  ];
}

/// The IDs of the [items] that [accounts] already holds, matched by ID or
/// by credential, each item on its own.
Set<String> heldAccountIds(List<Account> accounts, List<Account> items) {
  final ids = {for (final account in accounts) account.id};
  final held = {for (final account in accounts) _credential(account)};
  return {
    for (final item in items)
      if (ids.contains(item.id) || held.contains(_credential(item))) item.id,
  };
}

/// Merges [incoming] into [local] for a restore.
///
/// Accounts match by ID. The newer edit wins and a tie keeps the local copy.
/// A HOTP account keeps the higher of the two counters, so no code is
/// offered twice. The same ID with a different credential is rejected.
///
/// An incoming account whose credential the vault already holds under
/// another ID is a duplicate: it is reported through [onDuplicate] and left
/// out, and a HOTP account that holds it takes the higher counter. Incoming
/// accounts that share a credential are added once. Everything else is
/// added.
List<Account> mergeVaultAccounts(
  List<Account> local,
  List<Account> incoming, {
  void Function(Account duplicate)? onDuplicate,
}) {
  final byId = _latestById(local);
  // Each credential and the ID of the first account that holds it.
  final holders = <_Credential, String>{
    for (final account in byId.values.toList().reversed)
      ?_credential(account): account.id,
  };
  for (final item in _latestById(incoming).values) {
    final key = _credential(item);
    final existing = byId[item.id];
    if (existing != null) {
      if (key != _credential(existing)) throw AppError.unsupportedFile;
      final newer = item.updatedAt > existing.updatedAt ? item : existing;
      byId[item.id] = newer.copyWith(
        counter: max(item.counter, existing.counter),
      );
      continue;
    }
    final holder = key == null ? null : byId[holders[key]];
    if (holder != null) {
      if (item.counter > holder.counter) {
        byId[holder.id] = holder.copyWith(counter: item.counter);
      }
      onDuplicate?.call(item);
      continue;
    }
    byId[item.id] = item;
    if (key != null) holders[key] = item.id;
  }
  return byId.values.toList();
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

_Credential? _credential(Account account) {
  final secret = OtpRules.decodeSecret(account.secret);
  if (secret == null) return null;
  return (
    account.kind,
    base64Encode(secret),
    account.algorithm,
    account.digits,
    account.kind == OtpKind.hotp ? 0 : account.period,
  );
}
