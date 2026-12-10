import 'dart:io';

import 'package:authenticator/features/settings/domain/app_settings.dart';
import 'package:authenticator/features/vault/data/vault_storage.dart';
import 'package:authenticator/features/vault/data/vault_store.dart';
import 'package:authenticator/features/vault/domain/lock_state.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;

  VaultStore newStore() =>
      VaultStore(repository: VaultRepository(directory: directory));

  Future<void> setLockAfter(VaultStore store, int seconds) => store.queue(
    () => store.commit(
      settings: AppSettings(lockAfter: Duration(seconds: seconds)),
    ),
  );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('bitanon-store-');
  });

  tearDown(() => directory.delete(recursive: true));

  test('starts empty and saves each change as the next revision', () async {
    final store = newStore();
    await store.load();
    expect(store.revision.number, 0);
    expect(store.hasData, isFalse);
    await setLockAfter(store, 30);
    expect(store.revision.number, 1);

    final reopened = newStore();
    await reopened.load();
    expect(reopened.revision.number, 1);
    expect(reopened.settings.lockAfter, const Duration(seconds: 30));
  });

  test('runs queued actions in order, past a failed one', () async {
    final store = newStore();
    final order = <int>[];
    final first = store.queue(() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      order.add(1);
    });
    final failing = store.queue<void>(() async {
      order.add(2);
      throw AppError.duplicate;
    });
    final third = store.queue(() async => order.add(3));
    await first;
    await expectLater(failing, throwsA(AppError.duplicate));
    await third;
    expect(order, [1, 2, 3]);
  });

  test('a save after another window saved reloads and reports it', () async {
    final mine = newStore();
    final theirs = newStore();
    await mine.load();
    await theirs.load();
    var reloads = 0;
    mine.onReload = () => reloads++;

    await setLockAfter(theirs, 60);
    await expectLater(setLockAfter(mine, 30), throwsA(AppError.staleRevision));
    expect(reloads, 1);
    expect(mine.revision.number, 1);
    expect(mine.settings.lockAfter, const Duration(minutes: 1));

    // After the reload, the next change lands.
    await setLockAfter(mine, 30);
    expect(mine.revision.number, 2);
  });

  test('a commit replaces only the parts it is given', () async {
    final store = newStore();
    await store.load();
    final data = File('test/fixtures/formats/vaults.txt').readAsStringSync();
    await store.queue(() => store.commit(data: data));
    await setLockAfter(store, 30);
    await store.queue(
      () => store.commit(lock: const LockState(biometric: true)),
    );
    final reopened = newStore();
    await reopened.load();
    expect(reopened.data, data);
    expect(reopened.hasData, isTrue);
    expect(reopened.settings.lockAfter, const Duration(seconds: 30));
    expect(reopened.lock.biometric, isTrue);
    expect(reopened.revision.number, 3);
  });
}
