import '../../accounts/domain/account.dart';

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
