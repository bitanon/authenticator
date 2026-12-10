import 'dart:convert';

import '../../../shared/errors.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/vault.dart';

export 'vault_repository_native.dart'
    if (dart.library.js_interop) 'vault_repository_web.dart';

/// One complete, numbered snapshot of the catalog and every encrypted vault,
/// archived vaults included. Storage replaces the whole snapshot at once and
/// only accepts the direct successor of the stored one.
class VaultRevision {
  const VaultRevision(this.number, this.catalog, this.blobs);

  final int number;
  final CatalogState catalog;
  final Map<String, String> blobs;

  static const empty = VaultRevision(0, CatalogState.empty, {});

  String encode() => jsonEncode({
    'revision': number,
    'catalog': catalog.toJson(),
    'blobs': blobs,
  });

  /// Throws [AppError.unsupportedFile] unless every cataloged vault has
  /// exactly one stored blob.
  static VaultRevision decode(String text) {
    final Object? map;
    try {
      map = jsonDecode(text);
    } on FormatException {
      throw AppError.unsupportedFile;
    }
    if (map
        case {
          'revision': final int number,
          'catalog': final Object? catalogJson,
          'blobs': final Map<String, Object?> stored,
        }
        when number >= 0) {
      final catalog = CatalogState.fromJson(catalogJson);
      final blobs = <String, String>{
        for (final vault in catalog.vaults)
          if (stored[vault.id] case final String blob) vault.id: blob,
      };
      if (blobs.length != catalog.vaults.length ||
          blobs.length != stored.length) {
        throw AppError.unsupportedFile;
      }
      return VaultRevision(number, catalog, Map.unmodifiable(blobs));
    }
    throw AppError.unsupportedFile;
  }
}

/// Every vault record, the vault opened last and the app settings. Holds no
/// secrets.
class CatalogState {
  const CatalogState({
    this.vaults = const [],
    this.activeId,
    this.settings = const AppSettings(),
  });

  static const version = 1;
  static const empty = CatalogState();

  /// All records, including vaults in Archived vaults.
  final List<VaultRecord> vaults;

  /// The vault opened last. Never an archived vault.
  final String? activeId;
  final AppSettings settings;

  /// The vaults in use, without those in Archived vaults.
  List<VaultRecord> get activeVaults => [
    for (final vault in vaults)
      if (!vault.isArchived) vault,
  ];

  Map<String, Object?> toJson() => {
    'version': version,
    'vaults': [for (final vault in vaults) vault.toJson()],
    'activeId': activeId,
    'settings': settings.toJson(),
  };

  /// A copy with the given parts replaced. When the last-used vault is
  /// missing or archived, the first vault in use takes its place.
  CatalogState copyWith({
    List<VaultRecord>? vaults,
    String? activeId,
    AppSettings? settings,
  }) {
    final records = List<VaultRecord>.unmodifiable(vaults ?? this.vaults);
    final wanted = activeId ?? this.activeId;
    final inUse = [
      for (final vault in records)
        if (!vault.isArchived) vault.id,
    ];
    return CatalogState(
      vaults: records,
      activeId: inUse.contains(wanted) ? wanted : inUse.firstOrNull,
      settings: settings ?? this.settings,
    );
  }

  /// A copy with the record that has [record]'s ID replaced by it.
  CatalogState withRecord(VaultRecord record) => copyWith(
    vaults: [
      for (final vault in vaults) vault.id == record.id ? record : vault,
    ],
  );

  /// Skips invalid records and repeated IDs. When the last-used vault is
  /// missing, unknown or archived, the first vault in use takes its place.
  /// Throws [AppError.unsupportedFile] for an unknown version.
  static CatalogState fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['version'] != version) {
      throw AppError.unsupportedFile;
    }
    final list = json['vaults'];
    if (list is! List<Object?>) throw AppError.unsupportedFile;
    final vaults = <VaultRecord>[];
    final seen = <String>{};
    for (final item in list) {
      final record = VaultRecord.fromJson(item);
      if (record != null && seen.add(record.id)) vaults.add(record);
    }
    final last = json['activeId'];
    return CatalogState(
      settings: AppSettings.fromJson(json['settings']),
    ).copyWith(vaults: vaults, activeId: last is String ? last : null);
  }
}
