import 'package:authenticator/logic/accounts/account_search.dart';
import 'package:authenticator/models/account.dart';
import 'package:authenticator/vault/rules/account_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Color;

Account _account({
  required String issuer,
  required String label,
  bool pinned = false,
}) => Account(
  id: accountIdFromQr('$issuer:$label'),
  issuer: issuer,
  label: label,
  secret: 'JBSWY3DPEHPK3PXP',
  color: const Color(0xFF123456),
  kind: OtpKind.totp,
  algorithm: 'SHA-1',
  digits: 6,
  period: 30,
  counter: 0,
  pinned: pinned,
  updatedAt: 0,
);

void main() {
  group('filterAccounts', () {
    final all = [
      _account(issuer: 'GitHub', label: 'alice'),
      _account(issuer: 'GitLab', label: 'carol'),
      _account(issuer: 'Google', label: 'bob', pinned: true),
      _account(issuer: 'Amazon', label: 'dave', pinned: true),
      _account(issuer: 'Lab Corp', label: 'erin'),
    ];
    List<String> issuers(String query) => [
      for (final account in filterAccounts(all, query)) account.issuer,
    ];

    test('lists pinned accounts first, then A to Z', () {
      expect(issuers(''), ['Amazon', 'Google', 'GitHub', 'GitLab', 'Lab Corp']);
    });

    test('sorts an account with no service by its account name', () {
      final mixed = [
        _account(issuer: 'Amazon', label: 'dave'),
        _account(issuer: '', label: 'zeta'),
        _account(issuer: 'GitHub', label: 'bob'),
        _account(issuer: 'GitHub', label: 'alice'),
      ];
      expect(
        [for (final account in filterAccounts(mixed, '')) account.label],
        ['dave', 'alice', 'bob', 'zeta'],
      );
    });

    test('puts word prefixes before other substrings', () {
      expect(issuers('lab'), ['Lab Corp', 'GitLab']);
    });

    test('puts pinned accounts first within a rank', () {
      expect(issuers('g'), ['Google', 'GitHub', 'GitLab']);
    });

    test('finds a near match last', () {
      expect(issuers('gihtub'), ['GitHub']);
      expect(issuers('carl'), ['GitLab']);
      expect(issuers('zzzz'), isEmpty);
    });
  });

  group('accountToCopy', () {
    final github = _account(issuer: 'GitHub', label: 'alice');
    final gitlab = _account(issuer: 'GitLab', label: 'carol');

    test('copies the only match', () {
      expect(accountToCopy([github], 'gihtub'), github);
    });

    test('copies the first match when it starts a word', () {
      expect(accountToCopy([github, gitlab], 'git'), github);
      expect(accountToCopy([github, gitlab], 'hub'), github);
    });

    test('copies nothing when the first is only a near match', () {
      expect(accountToCopy([github, gitlab], 'gihtub'), isNull);
      expect(accountToCopy([], 'git'), isNull);
    });
  });
}
