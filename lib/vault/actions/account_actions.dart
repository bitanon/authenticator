import 'dart:math' show max, min;

import '../../models/account.dart';
import '../../models/account_credential.dart';
import '../../models/app_error.dart';
import '../../models/otp_rules.dart';
import '../../models/vault_data.dart';
import '../rules/account_merge.dart';
import '../rules/account_rules.dart';
import '../session/session_controller.dart';
import '../session/vault_session.dart';

/// Changes to the accounts of the vaults in use. Each one is saved as one
/// revision and counts as a change since the last backup.
class AccountActions {
  AccountActions(this.session, this.now);

  final SessionController session;
  final DateTime Function() now;

  /// Adds [account] to vault [vaultId] unless it holds it already. Returns
  /// false for a duplicate. Adding an account again clears its deletion
  /// record.
  Future<bool> add(String vaultId, Account account) async =>
      await import(vaultId, [account]) == 1;

  /// Adds the [items] vault [vaultId] doesn't hold yet and returns how many.
  /// The user chose each one, so their deletion records are cleared. Throws
  /// [AppError.invalidInput] for settings the code engine doesn't support,
  /// since stored vaults that hold one no longer open.
  Future<int> import(String vaultId, List<Account> items) async {
    if (items.any((account) => !account.isUsable)) {
      throw const AppError.invalidInput(
        "Bitanon can't make codes with these settings.",
      );
    }
    return _withVault(vaultId, (open, vault) async {
      final added = newAccounts(vault.contents.accounts, items);
      if (added.isEmpty) return 0;
      await _save(open, [vault.withContents(vault.contents.adding(added))]);
      return added.length;
    });
  }

  /// Renames account [id].
  Future<void> edit(
    String vaultId,
    String id, {
    required String issuer,
    required String label,
  }) {
    final (newIssuer, newLabel) = (
      cleanAccountName(issuer),
      cleanAccountName(label),
    );
    return _update(
      vaultId,
      id,
      (account) => account.issuer == newIssuer && account.label == newLabel
          ? null
          : account.copyWith(issuer: newIssuer, label: newLabel),
    );
  }

  Future<void> setPinned(String vaultId, String id, bool pinned) => _update(
    vaultId,
    id,
    (account) =>
        account.pinned == pinned ? null : account.copyWith(pinned: pinned),
  );

  /// Moves a HOTP account on to its next code.
  Future<void> advanceCounter(String vaultId, String id) => _update(
    vaultId,
    id,
    (account) =>
        account.kind != OtpKind.hotp || account.counter >= OtpRules.maxCounter
        ? null
        : account.copyWith(counter: account.counter + 1),
  );

  /// Moves account [id] to Archived accounts and records it, so restoring
  /// a backup never brings it back.
  Future<void> archive(String vaultId, String id) =>
      _withVault(vaultId, (open, vault) async {
        final held = vault.contents;
        final account = _find(held.accounts, id);
        if (account == null) return;
        final next = held.removing(account);
        await _save(open, [
          vault.withContents(
            next.copyWith(
              archived: [
                ...held.archivedWithout(id),
                (account: account, archivedAt: now()),
              ],
            ),
          ),
        ]);
      });

  /// Brings account [id] back from Archived accounts and clears its
  /// deletion record. Returns false when the vault holds it again already,
  /// and drops it from Archived accounts then.
  Future<bool> restore(String vaultId, String id) => _withVault(vaultId, (
    open,
    vault,
  ) async {
    final held = vault.contents;
    final item = held.archived
        .where((item) => item.account.id == id)
        .firstOrNull;
    if (item == null) return false;
    final back = newAccounts(held.accounts, [item.account]);
    // Restoring is a deliberate choice, so the record goes even when the
    // vault holds the account again already.
    final next = held
        .adding(back)
        .copyWith(
          deleted: held.deleted.difference({
            accountCredentialFingerprint(item.account),
          }),
          archived: held.archivedWithout(id),
        );
    await _save(open, [vault.withContents(next)]);
    return back.isNotEmpty;
  });

  /// Removes account [id] from Archived accounts for good. Its deletion
  /// record stays.
  Future<void> deleteForever(String vaultId, String id) =>
      _withVault(vaultId, (open, vault) async {
        final held = vault.contents;
        if (!held.archived.any((item) => item.account.id == id)) return;
        await _save(open, [
          vault.withContents(held.copyWith(archived: held.archivedWithout(id))),
        ]);
      });

  /// Removes every archived account for good. The deletion records stay.
  Future<void> deleteAllForever(String vaultId) =>
      _withVault(vaultId, (open, vault) async {
        if (vault.contents.archived.isEmpty) return;
        await _save(open, [
          vault.withContents(vault.contents.copyWith(archived: const [])),
        ]);
      });

  /// Copies account [id] from vault [vaultId] into vault [targetId], or
  /// moves it there with [move]. Both vaults are saved as one revision. A
  /// move records the deletion in the first vault without archiving it.
  /// Returns false when the target already holds the account.
  Future<bool> transfer(
    String vaultId,
    String id, {
    required String targetId,
    bool move = false,
  }) => _withVault(vaultId, (open, source) async {
    if (targetId == vaultId) {
      throw const AppError.invalidInput('Choose another vault.');
    }
    final target = open.data.inUse(targetId);
    final account =
        _find(source.contents.accounts, id) ?? (throw AppError.staleRevision);
    if (newAccounts(target.contents.accounts, [account]).isEmpty) return false;
    await _save(open, [
      target.withContents(target.contents.adding([account])),
      if (move) source.withContents(source.contents.removing(account)),
    ]);
    return true;
  });

  /// Runs [action] on vault [vaultId] while it is in use, in the open
  /// session.
  Future<T> _withVault<T>(
    String vaultId,
    Future<T> Function(VaultSession open, Vault vault) action,
  ) => session.withSession((open) => action(open, open.data.inUse(vaultId)));

  Future<void> _update(
    String vaultId,
    String id,
    Account? Function(Account) change,
  ) => _withVault(vaultId, (open, vault) async {
    final held = vault.contents;
    final index = held.accounts.indexWhere((account) => account.id == id);
    if (index < 0) return;
    final current = held.accounts[index];
    final next = change(current);
    if (next == null) return;
    // Later than the last edit, so a merge keeps this copy, but never past
    // what a stored account may hold.
    final stamp = min(
      max(now().millisecondsSinceEpoch, current.updatedAt + 1),
      OtpRules.maxCounter,
    );
    final accounts = [...held.accounts]
      ..[index] = next.copyWith(updatedAt: stamp);
    await _save(open, [vault.withContents(held.copyWith(accounts: accounts))]);
  });

  /// Saves [changed] vaults as one revision.
  Future<void> _save(VaultSession open, List<Vault> changed) {
    var data = open.data;
    for (final vault in changed) {
      data = data.withVault(vault);
    }
    return session.save(open, data, accountsChanged: true);
  }

  static Account? _find(List<Account> accounts, String id) =>
      accounts.where((account) => account.id == id).firstOrNull;
}
