import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show FocusNode, WidgetBuilder;

/// A page opened over the vault and account panes, such as Settings.
@immutable
class ShellPage {
  const ShellPage(this.name, this.builder, {this.ofVault = false});

  /// Unique among open pages. Opening a page with the same name replaces
  /// it.
  final String name;
  final WidgetBuilder builder;

  /// Whether the page belongs to the chosen vault, so it glows in its color.
  final bool ofVault;
}

/// What the shell shows: the chosen vault, the chosen account and the pages
/// opened over them. Every layout builds itself from this.
class ShellState extends ChangeNotifier {
  String? _vaultId;
  String? _accountId;
  List<ShellPage> _pages = const [];

  /// The account search field, so a shortcut can reach it from anywhere.
  final searchFocus = FocusNode(debugLabel: 'search');

  String? get vaultId => _vaultId;
  String? get accountId => _accountId;
  List<ShellPage> get pages => _pages;

  /// Shows vault [id], or the vault list with null. Closes open pages.
  void selectVault(String? id) {
    _vaultId = id;
    _accountId = null;
    _pages = const [];
    notifyListeners();
  }

  /// Shows account [id] of the chosen vault, or none with null.
  void selectAccount(String? id) {
    _accountId = id;
    _pages = const [];
    notifyListeners();
  }

  void open(ShellPage page) {
    _pages = [..._pages.where((open) => open.name != page.name), page];
    notifyListeners();
  }

  /// Replaces the page named [name] with [page], such as a scan with its
  /// results.
  void replace(String name, ShellPage page) {
    _pages = [
      for (final open in _pages)
        if (open.name != name && open.name != page.name) open,
      page,
    ];
    notifyListeners();
  }

  void close(String name) {
    if (!_pages.any((page) => page.name == name)) return;
    _pages = [..._pages.where((page) => page.name != name)];
    notifyListeners();
  }

  /// Called when the user leaves the page named [name].
  void left(String? name) => switch (name) {
    vaultPage => selectVault(null),
    detailPage => selectAccount(null),
    _ => close(name ?? ''),
  };

  /// Closes the chosen account and every page, as when the app locks. The
  /// chosen vault stays, so unlocking returns to it.
  void reset() {
    if (_accountId == null && _pages.isEmpty) return;
    _accountId = null;
    _pages = const [];
    notifyListeners();
  }

  @override
  void dispose() {
    searchFocus.dispose();
    super.dispose();
  }

  static const rootPage = 'root';
  static const vaultPage = 'vault';
  static const detailPage = 'detail';
}
