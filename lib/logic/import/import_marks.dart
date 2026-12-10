import '../../models/account.dart';
import '../../models/account_credential.dart';
import '../../models/vault_data.dart';
import '../../vault/rules/account_merge.dart';

/// How found accounts stand against the vault they would join, by ID.
typedef ImportMarks = ({
  /// Already in the vault, or the same as an account above in the list.
  Set<String> held,

  /// Held because an account above in the list is the same one.
  Set<String> repeats,

  /// Ones the vault deleted, which start unticked.
  Set<String> deleted,

  /// Ticked at first: new to the vault and not deleted from it.
  Set<String> chosen,
});

/// Marks each of [found] against [vault], the contents it would join.
ImportMarks importMarks(VaultContents vault, List<Account> found) {
  final fresh = {
    for (final account in newAccounts(vault.accounts, found)) account.id,
  };
  final held = {
    for (final account in found)
      if (!fresh.contains(account.id)) account.id,
  };
  final deleted = {
    for (final account in found)
      if (vault.deleted.contains(accountCredentialFingerprint(account)))
        account.id,
  };
  return (
    held: held,
    repeats: {
      for (final account in found)
        if (held.contains(account.id) &&
            newAccounts(vault.accounts, [account]).isNotEmpty)
          account.id,
    },
    deleted: deleted,
    chosen: {...fresh}..removeAll(deleted),
  );
}
