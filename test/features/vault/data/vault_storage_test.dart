import 'dart:convert';

import 'package:authenticator/features/settings/domain/app_settings.dart';
import 'package:authenticator/features/vault/data/vault_storage.dart';
import 'package:authenticator/features/vault/domain/vault.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

Matcher get _unsupported => throwsA(same(AppError.unsupportedFile));

void main() {
  final created = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  final work = VaultRecord(
    id: 'work',
    name: 'Work',
    createdAt: created,
    biometric: true,
    changedAt: created,
  );
  final home = VaultRecord(id: 'home', name: 'Home', createdAt: created);
  final old = VaultRecord(
    id: 'old',
    name: 'Old',
    createdAt: created,
  ).withArchivedAt(created);
  const settings = AppSettings(
    theme: ThemeMode.dark,
    lockAfter: Duration(seconds: 30),
    lockOnLeave: true,
  );

  group('CatalogState', () {
    test('round-trips records, the last vault and settings', () {
      final catalog = CatalogState(
        vaults: [work, home, old],
        activeId: 'home',
        settings: settings,
      );
      final read = CatalogState.fromJson(
        jsonDecode(jsonEncode(catalog.toJson())),
      );
      expect(read.vaults, [work, home, old]);
      expect(read.activeId, 'home');
      expect(read.settings, settings);
      expect(read.activeVaults, [work, home]);
    });

    test('never picks an archived or unknown vault as the last one', () {
      CatalogState read(String? activeId, List<VaultRecord> vaults) =>
          CatalogState.fromJson(
            CatalogState(vaults: vaults, activeId: activeId).toJson(),
          );
      expect(read('old', [old, work, home]).activeId, 'work');
      expect(read('gone', [work]).activeId, 'work');
      expect(read(null, [old]).activeId, isNull);
    });

    test('skips broken records and repeated IDs', () {
      final json = CatalogState(vaults: [work]).toJson();
      json['vaults'] = [
        work.toJson(),
        {...work.toJson(), 'name': 'Again'},
        {'id': 'no-name'},
        {...home.toJson(), 'id': allVaultsId},
        'nonsense',
        home.toJson(),
      ];
      expect(CatalogState.fromJson(json).vaults, [work, home]);
    });

    test('rejects an unknown version', () {
      for (final json in [
        {...CatalogState.empty.toJson(), 'version': 2},
        {'version': 1},
        'text',
      ]) {
        expect(() => CatalogState.fromJson(json), _unsupported);
      }
    });
  });

  group('VaultRevision', () {
    final catalog = CatalogState(
      vaults: [work, old],
      activeId: 'work',
      settings: settings,
    );
    const blobs = {'work': 'sealed work', 'old': 'sealed old'};

    test('round-trips, archived vaults included', () {
      final text = VaultRevision(7, catalog, blobs).encode();
      final read = VaultRevision.decode(text);
      expect(read.number, 7);
      expect(read.catalog.vaults, [work, old]);
      expect(read.catalog.settings, settings);
      expect(read.blobs, blobs);
    });

    test('needs exactly one blob for each vault', () {
      for (final stored in [
        {'work': 'w'},
        {...blobs, 'extra': 'x'},
        {'work': 'w', 'old': 5},
      ]) {
        final text = jsonEncode({
          'revision': 1,
          'catalog': catalog.toJson(),
          'blobs': stored,
        });
        expect(() => VaultRevision.decode(text), _unsupported);
      }
    });

    test('rejects a damaged revision', () {
      final negative = jsonEncode({
        'revision': -1,
        'catalog': catalog.toJson(),
        'blobs': blobs,
      });
      for (final text in ['{', '[]', negative]) {
        expect(() => VaultRevision.decode(text), _unsupported, reason: text);
      }
    });
  });
}
