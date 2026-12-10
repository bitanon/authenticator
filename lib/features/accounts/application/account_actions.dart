import 'dart:math' show max, min;

import '../../../shared/errors.dart';
import '../../vault/application/session_controller.dart';
import '../../vault/application/vault_session.dart';
import '../../vault/data/vault_codec.dart';
import '../../vault/data/vault_store.dart';
import '../domain/account.dart';
import '../domain/account_merge.dart';
import '../domain/otp.dart';

/// Changes to the accounts of the open vault. Each one is saved as one
/// revision and marks the vault as changed since its last backup.
class AccountActions {
  AccountActions(this.store, this.session, this.changed, this.now);

  final VaultStore store;
  final SessionController session;
  final void Function() changed;
  final DateTime Function() now;

  /// Adds [account] unless the vault already holds it. Returns false for a
  /// duplicate. Adding an account again clears its deletion record.
  Future<bool> add(Account account) async => await import([account]) == 1;

  /// Adds the [items] the vault doesn't hold yet and returns how many. The
  /// user chose each one, so their deletion records are cleared. Throws
  /// [AppError.invalidInput] for settings the code engine doesn't support,
  /// since a stored vault that holds one no longer opens.
  Future<int> import(List<Account> items) => session.withSession((open) async {
    if (items.any((account) => !account.isUsable)) {
      throw const AppError.invalidInput(
        "Bitanon can't make codes with these settings.",
      );
    }
    final added = newAccounts(open.accounts, items);
    if (added.isEmpty) return 0;
    await _save(open, (
      accounts: [...open.accounts, ...added],
      deleted: _without(open.deleted, added),
      trash: open.trash,
    ));
    return added.length;
  });

  /// Renames account [id].
  Future<void> edit(
    String id, {
    required String issuer,
    required String label,
  }) {
    final (newIssuer, newLabel) = (
      cleanAccountName(issuer),
      cleanAccountName(label),
    );
    return _update(
      id,
      (account) => account.issuer == newIssuer && account.label == newLabel
          ? null
          : account.copyWith(issuer: newIssuer, label: newLabel),
    );
  }

  Future<void> setPinned(String id, bool pinned) => _update(
    id,
    (account) =>
        account.pinned == pinned ? null : account.copyWith(pinned: pinned),
  );

  /// Moves a HOTP account on to its next code.
  Future<void> advanceCounter(String id) => _update(
    id,
    (account) =>
        account.kind != OtpKind.hotp || account.counter >= Otp.maxCounter
        ? null
        : account.copyWith(counter: account.counter + 1),
  );

  /// Moves account [id] to the trash and records its deletion, so restoring
  /// a backup never brings it back.
  Future<void> delete(String id) => session.withSession((open) async {
    final account = _find(open.accounts, id);
    if (account == null) return;
    await _save(open, (
      accounts: [
        for (final item in open.accounts)
          if (item.id != id) item,
      ],
      deleted: {...open.deleted, accountCredentialFingerprint(account)},
      trash: [
        ..._withoutTrashed(open.trash, id),
        (account: account, deletedAt: now()),
      ],
    ));
  });

  /// Brings account [id] back from the trash and clears its deletion record.
  /// Returns false when the vault holds it again already, and drops it from
  /// the trash then. With [vaultId], such as for Undo, throws
  /// [AppError.sessionChanged] unless that vault is the open one.
  Future<bool> restore(String id, {String? vaultId}) => session.withSession((
    open,
  ) async {
    if (vaultId != null && vaultId != open.id) throw AppError.sessionChanged;
    final item = open.trash.where((item) => item.account.id == id).firstOrNull;
    if (item == null) return false;
    final back = newAccounts(open.accounts, [item.account]);
    await _save(open, (
      accounts: [...open.accounts, ...back],
      deleted: _without(open.deleted, [item.account]),
      trash: _withoutTrashed(open.trash, id),
    ));
    return back.isNotEmpty;
  });

  /// Removes account [id] from the trash for good. Its deletion record
  /// stays.
  Future<void> deleteForever(String id) => session.withSession((open) async {
    if (!open.trash.any((item) => item.account.id == id)) return;
    await _save(open, (
      accounts: open.accounts,
      deleted: open.deleted,
      trash: _withoutTrashed(open.trash, id),
    ));
  });

  /// Removes everything in the trash for good. The deletion records stay.
  Future<void> emptyTrash() => session.withSession((open) async {
    if (open.trash.isEmpty) return;
    await _save(open, (
      accounts: open.accounts,
      deleted: open.deleted,
      trash: const [],
    ));
  });

  /// Copies account [id] into vault [targetId], opened with [passphrase]
  /// or, when it is null, with biometrics, or moves it there with [move]. Both vaults are saved as one revision.
  /// A move records the deletion in this vault without using its trash.
  /// Returns false when the target already holds the account.
  Future<bool> transfer(
    String id, {
    required String targetId,
    required String? passphrase,
    bool move = false,
  }) => session.withSession((open) async {
    if (targetId == open.id) {
      throw const AppError.invalidInput('Choose another vault.');
    }
    final account = _find(open.accounts, id) ?? (throw AppError.staleRevision);
    final target = VaultSession.open(
      await session.checkCredential(targetId, passphrase),
    );
    try {
      session.ensure(open);
      if (newAccounts(target.accounts, [account]).isEmpty) return false;
      final time = now();
      final blobs = {
        ...store.blobs,
        targetId: target.seal((
          accounts: [...target.accounts, account],
          deleted: _without(target.deleted, [account]),
          trash: target.trash,
        )),
      };
      var catalog = store.catalog.withRecord(
        store.activeRecord(targetId).copyWith(changedAt: time),
      );
      VaultPayload? source;
      if (move) {
        source = (
          accounts: [
            for (final item in open.accounts)
              if (item.id != id) item,
          ],
          deleted: {...open.deleted, accountCredentialFingerprint(account)},
          trash: open.trash,
        );
        blobs[open.id] = open.seal(source);
        catalog = catalog.withRecord(
          store.activeRecord(open.id).copyWith(changedAt: time),
        );
      }
      await store.commit(catalog, blobs);
      if (source != null) open.payload = source;
      changed();
      return true;
    } finally {
      target.wipe();
    }
  });

  Future<void> _update(String id, Account? Function(Account) change) =>
      session.withSession((open) async {
        final index = open.accounts.indexWhere((account) => account.id == id);
        if (index < 0) return;
        final current = open.accounts[index];
        final next = change(current);
        if (next == null) return;
        // Later than the last edit, so a merge keeps this copy, but never
        // past what a stored account may hold.
        final stamp = min(
          max(now().millisecondsSinceEpoch, current.updatedAt + 1),
          Otp.maxCounter,
        );
        await _save(open, (
          accounts: [...open.accounts]
            ..[index] = next.copyWith(updatedAt: stamp),
          deleted: open.deleted,
          trash: open.trash,
        ));
      });

  Future<void> _save(VaultSession open, VaultPayload next) async {
    final record = store.activeRecord(open.id).copyWith(changedAt: now());
    await store.commit(store.catalog.withRecord(record), {
      ...store.blobs,
      open.id: open.seal(next),
    });
    open.payload = next;
    changed();
  }

  static Account? _find(List<Account> accounts, String id) =>
      accounts.where((account) => account.id == id).firstOrNull;

  static Set<String> _without(Set<String> deleted, List<Account> accounts) =>
      deleted.difference(accounts.map(accountCredentialFingerprint).toSet());

  static List<TrashedAccount> _withoutTrashed(
    List<TrashedAccount> trash,
    String id,
  ) => [
    for (final item in trash)
      if (item.account.id != id) item,
  ];
}
