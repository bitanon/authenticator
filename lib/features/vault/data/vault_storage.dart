import 'dart:convert';

import '../domain/vault.dart';

export 'vault_repository_native.dart'
    if (dart.library.js_interop) 'vault_repository_web.dart';

/// One complete, numbered snapshot of the catalog and every encrypted vault.
/// Storage replaces the whole snapshot at once and only accepts the direct
/// successor of the stored one.
class VaultRevision {
  final int number;
  final CatalogState catalog;
  final Map<String, String> blobs;

  const VaultRevision(this.number, this.catalog, this.blobs);
  static const empty = VaultRevision(0, CatalogState.empty, {});

  String encode() => jsonEncode({
    'revision': number,
    'catalog': catalog.toJson(),
    'blobs': blobs,
  });

  /// Throws [FormatException] unless every cataloged vault has exactly one
  /// stored blob.
  static VaultRevision decode(String text) {
    final map = jsonDecode(text);
    if (map is! Map<String, dynamic>) {
      throw const FormatException('Invalid vault revision');
    }
    final number = map['revision'];
    final stored = map['blobs'];
    if (number is! int || number < 0 || stored is! Map<String, dynamic>) {
      throw const FormatException('Invalid vault revision');
    }
    final catalog = CatalogState.fromJson(map['catalog']);
    final blobs = <String, String>{
      for (final vault in catalog.vaults)
        if (stored[vault.id] case final String blob) vault.id: blob,
    };
    if (blobs.length != catalog.vaults.length ||
        blobs.length != stored.length) {
      throw const FormatException('Vault revision is incomplete');
    }
    return VaultRevision(number, catalog, Map.unmodifiable(blobs));
  }
}

/// The stored revision is not the one a write was prepared from.
class StaleVaultRevision implements Exception {
  const StaleVaultRevision();
}

/// The set of known vaults and which one is active. Contains no secrets.
class CatalogState {
  final List<VaultRecord> vaults;
  final String? activeId;

  const CatalogState({this.vaults = const [], this.activeId});

  static const empty = CatalogState();

  Map<String, dynamic> toJson() => {
    'version': 1,
    'vaults': [for (final vault in vaults) vault.toJson()],
    'activeId': activeId,
  };

  /// Skips invalid records and repeated IDs. If the active ID is missing or
  /// unknown, selects the first valid record. Invalid catalog documents throw
  /// [FormatException].
  static CatalogState fromJson(Object? json) {
    if (json is! Map<String, dynamic> || json['version'] != 1) {
      throw const FormatException('Invalid vault catalog');
    }
    final list = json['vaults'];
    if (list is! List) throw const FormatException('Invalid vault list');
    final vaults = <VaultRecord>[];
    final seen = <String>{};
    for (final item in list) {
      if (item is! Map<String, dynamic>) continue;
      final record = VaultRecord.fromJson(item);
      if (record != null && seen.add(record.id)) vaults.add(record);
    }
    final active = json['activeId'];
    return CatalogState(
      vaults: vaults,
      activeId: seen.contains(active)
          ? active as String
          : vaults.firstOrNull?.id,
    );
  }
}
