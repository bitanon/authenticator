import 'package:flutter/foundation.dart' show immutable;

import '../../models/account.dart';

/// A page opened over the vault and account panes. Its constructors read
/// like an enum: `shell.open(const AppPage.settings())`. The shell maps each
/// page to its screen in `app/shell/shell_pages.dart`.
@immutable
sealed class AppPage {
  const AppPage();

  const factory AppPage.settings() = SettingsPage;
  const factory AppPage.archivedAccounts() = ArchivedAccountsPage;
  const factory AppPage.archivedVaults() = ArchivedVaultsPage;
  const factory AppPage.restore() = RestorePage;
  const factory AppPage.scan() = ScanPage;
  const factory AppPage.enterSetupKey() = EnterSetupKeyPage;

  /// The export page for [accounts]. Open it only after access is confirmed.
  const factory AppPage.export(List<Account> accounts) = ExportPage;

  /// The review list for [found] accounts, from a scan or a file.
  const factory AppPage.review(
    List<Account> found, {
    required String source,
    int skipped,
    String? notice,
    bool plainFile,
  }) = ReviewPage;

  /// Unique among open pages. Opening a page with the same name replaces
  /// it.
  String get name;

  /// Whether the page belongs to the chosen vault, so it glows in its color.
  bool get ofVault => false;
}

final class SettingsPage extends AppPage {
  const SettingsPage();

  @override
  String get name => 'settings';
}

final class ArchivedAccountsPage extends AppPage {
  const ArchivedAccountsPage();

  @override
  String get name => 'archived-accounts';

  @override
  bool get ofVault => true;
}

final class ArchivedVaultsPage extends AppPage {
  const ArchivedVaultsPage();

  @override
  String get name => 'archived-vaults';
}

final class RestorePage extends AppPage {
  const RestorePage();

  @override
  String get name => 'restore';
}

final class ScanPage extends AppPage {
  const ScanPage();

  @override
  String get name => 'scan';

  @override
  bool get ofVault => true;
}

final class EnterSetupKeyPage extends AppPage {
  const EnterSetupKeyPage();

  @override
  String get name => 'enter-setup-key';

  @override
  bool get ofVault => true;
}

final class ExportPage extends AppPage {
  const ExportPage(this.accounts);

  final List<Account> accounts;

  @override
  String get name => 'export';

  @override
  bool get ofVault => true;
}

final class ReviewPage extends AppPage {
  const ReviewPage(
    this.found, {
    required this.source,
    this.skipped = 0,
    this.notice,
    this.plainFile = false,
  });

  final List<Account> found;

  /// Where the accounts came from, such as "From a QR code".
  final String source;

  /// How many entries the source held that Bitanon can't add.
  final int skipped;

  /// A note to show above the list, such as which part of an export this is.
  final String? notice;

  /// Whether the accounts came from an unencrypted export file.
  final bool plainFile;

  @override
  String get name => 'review';

  @override
  bool get ofVault => true;
}
