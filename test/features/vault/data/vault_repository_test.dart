import 'dart:io';

import 'package:authenticator/features/settings/domain/app_settings.dart';
import 'package:authenticator/features/vault/data/vault_storage.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late VaultRepository repository;

  File file(String name) => File('${directory.path}/$name');

  VaultRevision revision(int number) => VaultRevision(
    number,
    CatalogState(
      settings: AppSettings(lockAfter: Duration(seconds: number)),
    ),
    const {},
  );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('bitanon-repo-');
    repository = VaultRepository(directory: directory);
    await repository.save(revision(1));
  });

  tearDown(() => directory.delete(recursive: true));

  test('keeps a second copy of every revision', () async {
    await repository.save(revision(2));
    expect(
      file('vaults.copy.json').readAsStringSync(),
      file('vaults.json').readAsStringSync(),
    );
  });

  test('reads the copy when the main file is damaged or gone', () async {
    file('vaults.json').writeAsStringSync('{"revision": 1, "cat');
    expect((await repository.load()).number, 1);
    // A save still follows the revision the copy holds, and mends both.
    await repository.save(revision(2));
    expect((await repository.load()).number, 2);
    file('vaults.json').deleteSync();
    expect((await repository.load()).number, 2);
  });

  test('reports damage when neither file can be read', () async {
    file('vaults.json').writeAsBytesSync([0xFF, 0xFE, 0x00]);
    file('vaults.copy.json').writeAsStringSync('not json');
    await expectLater(repository.load(), throwsA(AppError.storageDamaged));
    await expectLater(
      repository.save(revision(2)),
      throwsA(AppError.storageDamaged),
    );
  });

  test('setting damaged files aside keeps them and starts over', () async {
    file('vaults.json').writeAsStringSync('damaged');
    file('vaults.copy.json').writeAsStringSync('damaged too');
    await repository.setAside();
    expect((await repository.load()).number, 0);
    final kept = directory
        .listSync()
        .map((entry) => entry.uri.pathSegments.last)
        .where((name) => name.startsWith('unreadable-'));
    expect(kept, hasLength(2));
    await repository.save(revision(1));
    expect((await repository.load()).number, 1);
  });
}
