import 'dart:math' show max;

import '../../models/account.dart';
import '../../models/account_credential.dart';
import '../../models/app_error.dart';

/// The [items] not already in [accounts], matched by ID or by credential.
/// Repeats within [items] are listed once.
List<Account> newAccounts(List<Account> accounts, List<Account> items) {
  final ids = {for (final account in accounts) account.id};
  final seen = {for (final account in accounts) accountCredential(account)};
  return [
    for (final item in items)
      if (!ids.contains(item.id) &&
          seen.add(accountCredential(item)) &&
          ids.add(item.id))
        item,
  ];
}

/// The IDs of the [items] that [accounts] already holds, matched by ID or
/// by credential, each item on its own.
Set<String> heldAccountIds(List<Account> accounts, List<Account> items) {
  final ids = {for (final account in accounts) account.id};
  final held = {for (final account in accounts) accountCredential(account)};
  return {
    for (final item in items)
      if (ids.contains(item.id) || held.contains(accountCredential(item)))
        item.id,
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
  final holders = <AccountCredential, String>{
    for (final account in byId.values.toList().reversed)
      ?accountCredential(account): account.id,
  };
  for (final item in _latestById(incoming).values) {
    final key = accountCredential(item);
    final existing = byId[item.id];
    if (existing != null) {
      if (key != accountCredential(existing)) throw AppError.unsupportedFile;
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
