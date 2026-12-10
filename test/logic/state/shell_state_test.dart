import 'package:authenticator/logic/state/app_pages.dart';
import 'package:authenticator/logic/state/shell_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ShellState shell;
  setUp(() => shell = ShellState());
  tearDown(() => shell.dispose());

  List<String> open() => [for (final page in shell.pages) page.name];

  test('opening a page again moves it to the top', () {
    shell
      ..open(const AppPage.settings())
      ..open(const AppPage.restore())
      ..open(const AppPage.settings());
    expect(open(), ['restore', 'settings']);
  });

  test('a scan is replaced by its review, so Back skips the scan', () {
    shell
      ..open(const AppPage.settings())
      ..open(const AppPage.scan())
      ..replace<ScanPage>(const AppPage.review([], source: 'From a QR code'));
    expect(open(), ['settings', 'review']);
  });

  test('close removes the page of that type only', () {
    shell
      ..open(const AppPage.settings())
      ..open(const AppPage.restore())
      ..close<RestorePage>();
    expect(open(), ['settings']);
    var notified = false;
    shell
      ..addListener(() => notified = true)
      ..close<RestorePage>();
    expect(notified, isFalse);
  });

  test('leaving a page closes it, or the account or vault under it', () {
    shell
      ..selectVault('v1')
      ..selectAccount('a1')
      ..open(const AppPage.archivedAccounts());
    shell.left('archived-accounts');
    expect(open(), isEmpty);
    shell.left(ShellState.detailPage);
    expect(shell.accountId, isNull);
    shell.left(ShellState.vaultPage);
    expect(shell.vaultId, isNull);
  });

  test('keepVaultIn returns to the list when the vault is gone', () {
    shell.selectVault('v1');
    shell.keepVaultIn(['v1', 'v2']);
    expect(shell.vaultId, 'v1');
    shell.keepVaultIn(['v2']);
    expect(shell.vaultId, isNull);
  });

  test('reset closes the account and pages but keeps the vault', () {
    shell
      ..selectVault('v1')
      ..selectAccount('a1')
      ..open(const AppPage.settings())
      ..reset();
    expect(shell.vaultId, 'v1');
    expect(shell.accountId, isNull);
    expect(open(), isEmpty);
  });

  test('pages of a vault say so', () {
    expect(const AppPage.settings().ofVault, isFalse);
    expect(const AppPage.archivedVaults().ofVault, isFalse);
    expect(const AppPage.restore().ofVault, isFalse);
    expect(const AppPage.archivedAccounts().ofVault, isTrue);
    expect(const AppPage.scan().ofVault, isTrue);
    expect(const AppPage.enterSetupKey().ofVault, isTrue);
    expect(const AppPage.export([]).ofVault, isTrue);
  });
}
