import '../../models/account.dart';
import '../../utils/match_rank.dart';

/// The accounts that match [query], best matches first: word prefixes, then
/// other substrings, then near matches (see [matchRank]). Within each group
/// pinned accounts come first, then the rest A to Z by the name each row
/// shows, then by account name.
List<Account> filterAccounts(List<Account> accounts, String query) {
  final ranked = [
    for (final account in accounts)
      if (matchRank(query, '${account.issuer} ${account.label}')
          case final rank?)
        (account: account, rank: rank),
  ];
  ranked.sort((a, b) {
    if (a.rank != b.rank) return a.rank.compareTo(b.rank);
    if (a.account.pinned != b.account.pinned) return a.account.pinned ? -1 : 1;
    final name = a.account.name.toLowerCase().compareTo(
      b.account.name.toLowerCase(),
    );
    if (name != 0) return name;
    return a.account.label.toLowerCase().compareTo(
      b.account.label.toLowerCase(),
    );
  });
  return [for (final item in ranked) item.account];
}

/// The account Enter in the search field copies, from [matches] for
/// [query]: the only match, or a first match that starts a word or is
/// exact. Null when the choice isn't clear.
Account? accountToCopy(List<Account> matches, String query) {
  final first = matches.firstOrNull;
  if (first == null) return null;
  final rank = matchRank(query, '${first.issuer} ${first.label}');
  return matches.length == 1 || (rank != null && rank <= 1) ? first : null;
}
