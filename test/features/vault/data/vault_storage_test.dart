import 'dart:convert';
import 'dart:io';

import 'package:authenticator/features/settings/domain/app_settings.dart';
import 'package:authenticator/features/vault/data/vault_storage.dart';
import 'package:authenticator/features/vault/domain/lock_state.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

Matcher get _unsupported => throwsA(same(AppError.unsupportedFile));

void main() {
  final data = File('test/fixtures/formats/vaults.txt').readAsStringSync();
  final backup = File('test/fixtures/formats/backup.anon').readAsStringSync();
  const settings = AppSettings(
    theme: ThemeMode.dark,
    lockAfter: Duration(seconds: 30),
    lockOnLeave: true,
  );
  final lock = const LockState(biometric: true).withWrongTries((
    count: 2,
    until: DateTime.fromMillisecondsSinceEpoch(1700000000000),
  ));
  final revision = VaultRevision(
    7,
    settings: settings,
    lock: lock,
    data: data,
  );

  Map<String, Object?> json() =>
      jsonDecode(revision.encode()) as Map<String, Object?>;

  test('round-trips settings, the lock state and the vaults', () {
    final read = VaultRevision.decode(revision.encode());
    expect(read.number, 7);
    expect(read.settings, settings);
    expect(read.lock, lock);
    expect(read.data, data);
  });

  test('holds no vaults until the passphrase is set', () {
    final read = VaultRevision.decode(VaultRevision.empty.encode());
    expect(read.number, 0);
    expect(read.data, isNull);
    expect(read.lock, LockState.initial);
  });

  test('next counts up and keeps what it is not given', () {
    final next = revision.next(lock: LockState.initial);
    expect(next.number, 8);
    expect(next.lock, LockState.initial);
    expect((next.settings, next.data), (settings, data));
  });

  test('rejects a damaged revision', () {
    final cases = <String, Object?>{
      'not JSON': '{',
      'a list': '[]',
      'version 2': {...json(), 'version': 2},
      'no version': json()..remove('version'),
      'negative': {...json(), 'revision': -1},
      'no settings': json()..remove('settings'),
      'no lock': json()..remove('lock'),
      'no data': json()..remove('data'),
      'data not text': {...json(), 'data': 5},
      'data not an envelope': {...json(), 'data': 'sealed'},
      'a backup as data': {...json(), 'data': backup},
    };
    cases.forEach((reason, value) {
      final text = value is String ? value : jsonEncode(value);
      expect(() => VaultRevision.decode(text), _unsupported, reason: reason);
    });
  });
}
