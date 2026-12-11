import 'dart:convert';
import 'dart:io';

import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/models/app_settings.dart';
import 'package:authenticator/models/lock_state.dart';
import 'package:authenticator/vault/storage/vault_revision.dart';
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
      'version 0': {...json(), 'version': 0},
      'version as text': {...json(), 'version': '2'},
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

  test('tells a later version apart from damage', () {
    final cases = <String, Object?>{
      'version 2': {...json(), 'version': 2},
      'version 2 in a new shape': {'version': 2, 'vaults': 'elsewhere'},
      'a later envelope': {
        ...json(),
        'data': data.replaceFirst('bitanon.1.', 'bitanon.2.'),
      },
    };
    cases.forEach((reason, value) {
      expect(
        () => VaultRevision.decode(jsonEncode(value)),
        throwsA(same(AppError.newerVersion)),
        reason: reason,
      );
    });
  });
}
