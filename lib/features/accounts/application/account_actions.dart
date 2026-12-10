import 'dart:math' show max, min;

import '../../../shared/errors.dart';
import '../../vault/application/session_controller.dart';
import '../../vault/application/vault_session.dart';
import '../../vault/domain/vault_data.dart';
import '../domain/account.dart';
import '../domain/account_merge.dart';
import '../domain/otp.dart';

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
        account.kind != OtpKind.hotp || account.counter >= Otp.maxCounter
        ? null
        : account.copyWith(counter: account.counter + 1),
  );

  /// Moves account [id] to the trash and records its deletion, so restoring
  /// a backup never brings it back.
  Future<void> delete(String vaultId, String id) =>
      _withVault(vaultId, (open, vault) async {
        final held = vault.contents;
        final account = _find(held.accounts, id);
        if (account == null) return;
        final next = held.removing(account);
        await _save(open, [
          vault.withContents(
            next.copyWith(
              trash: [
                ...held.trashWithout(id),
                (account: account, deletedAt: now()),
              ],
            ),
          ),
        ]);
      });

  /// Brings account [id] back from the trash and clears its deletion
  /// record. Returns false when the vault holds it again already, and drops
  /// it from the trash then.
  Future<bool> restore(String vaultId, String id) => _withVault(vaultId, (
    open,
    vault,
  ) async {
    final held = vault.contents;
    final item = held.trash.where((item) => item.account.id == id).firstOrNull;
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
          trash: held.trashWithout(id),
        );
    await _save(open, [vault.withContents(next)]);
    return back.isNotEmpty;
  });

  /// Removes account [id] from the trash for good. Its deletion record
  /// stays.
  Future<void> deleteForever(String vaultId, String id) =>
      _withVault(vaultId, (open, vault) async {
        final held = vault.contents;
        if (!held.trash.any((item) => item.account.id == id)) return;
        await _save(open, [
          vault.withContents(held.copyWith(trash: held.trashWithout(id))),
        ]);
      });

  /// Removes everything in the trash for good. The deletion records stay.
  Future<void> emptyTrash(String vaultId) =>
      _withVault(vaultId, (open, vault) async {
        if (vault.contents.trash.isEmpty) return;
        await _save(open, [
          vault.withContents(vault.contents.copyWith(trash: const [])),
        ]);
      });

  /// Copies account [id] from vault [vaultId] into vault [targetId], or
  /// moves it there with [move]. Both vaults are saved as one revision. A
  /// move records the deletion in the first vault without using its trash.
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
      Otp.maxCounter,
    );
    final accounts = [...held.accounts]
      ..[index] = next.copyWith(updatedAt: stamp);
    await _save(open, [vault.withContents(held.copyWith(accounts: accounts))]);
  });

  /// Saves [changed] vaults as one revision, as a change since the last
  /// backup.
  Future<void> _save(VaultSession open, List<Vault> changed) {
    var data = open.data;
    for (final vault in changed) {
      data = data.withVault(vault);
    }
    return session.save(open, data.copyWith(changedAt: now()));
  }

  static Account? _find(List<Account> accounts, String id) =>
      accounts.where((account) => account.id == id).firstOrNull;
}
