import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show FocusNode;

import 'app_pages.dart';

/// What the shell shows: the chosen vault, the chosen account and the pages
/// opened over them. Every layout builds itself from this.
class ShellState extends ChangeNotifier {
  String? _vaultId;
  String? _accountId;
  List<AppPage> _pages = const [];

  /// The account search field, so a shortcut can reach it from anywhere.
  final searchFocus = FocusNode(debugLabel: 'search');

  String? get vaultId => _vaultId;
  String? get accountId => _accountId;
  List<AppPage> get pages => _pages;

  /// Shows vault [id], or the vault list with null. Closes open pages.
  void selectVault(String? id) {
    _vaultId = id;
    _accountId = null;
    _pages = const [];
    notifyListeners();
  }

  /// Goes back to the vault list when the chosen vault is no longer among
  /// [activeIds], the vaults in use, as after it was archived.
  void keepVaultIn(Iterable<String> activeIds) {
    final chosen = _vaultId;
    if (chosen != null && !activeIds.contains(chosen)) selectVault(null);
  }

  /// Shows account [id] of the chosen vault, or none with null.
  void selectAccount(String? id) {
    _accountId = id;
    _pages = const [];
    notifyListeners();
  }

  /// Opens [page] on top, closing an open page of the same name first.
  void open(AppPage page) => _show(page, (open) => open.name == page.name);

  /// Puts [next] in place of the open page of type [T], as when a scan
  /// shows what it found. Back from [next] then skips the scan.
  void replace<T extends AppPage>(AppPage next) {
    assert(T != AppPage, 'Name the page to replace, as in replace<ScanPage>');
    _show(next, (open) => open is T || open.name == next.name);
  }

  /// Closes the open page of type [T], such as `close<RestorePage>()`.
  void close<T extends AppPage>() {
    assert(T != AppPage, 'Name the page to close, as in close<RestorePage>');
    _closeWhere((page) => page is T);
  }

  /// Called when the user leaves the page named [name].
  void left(String? name) => switch (name) {
    vaultPage => selectVault(null),
    detailPage => selectAccount(null),
    _ => _closeWhere((page) => page.name == name),
  };

  /// Closes the chosen account and every page, as when the app locks. The
  /// chosen vault stays, so unlocking returns to it.
  void reset() {
    if (_accountId == null && _pages.isEmpty) return;
    _accountId = null;
    _pages = const [];
    notifyListeners();
  }

  void _show(AppPage page, bool Function(AppPage open) closes) {
    _pages = [..._pages.where((open) => !closes(open)), page];
    notifyListeners();
  }

  void _closeWhere(bool Function(AppPage page) test) {
    if (!_pages.any(test)) return;
    _pages = [..._pages.where((page) => !test(page))];
    notifyListeners();
  }

  @override
  void dispose() {
    searchFocus.dispose();
    super.dispose();
  }

  /// The names of the pages every layout builds from the selection, under
  /// the open pages.
  static const rootPage = 'root';
  static const vaultPage = 'vault';
  static const detailPage = 'detail';
}
