import 'account.dart';

List<Account> newAccounts(List<Account> accounts, List<Account> items) {
  final ids = accounts.map((a) => a.id).toSet();
  final seen = accounts.map((a) => (a.issuer, a.secret)).toSet();
  final added = <Account>[];
  for (final item in items) {
    if (!seen.add((item.issuer, item.secret))) continue;
    var id = item.id;
    var suffix = 0;
    while (!ids.add(id)) {
      id = '${item.id}-${++suffix}';
    }
    added.add(id == item.id ? item : item.copyWith(id: id));
  }
  return added;
}
