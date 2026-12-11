import 'dart:convert';
import 'dart:io';

import 'package:authenticator/models/app_error.dart';
import 'package:authenticator/models/app_settings.dart';
import 'package:authenticator/vault/storage/vault_revision.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late VaultRepository repository;

  File file(String name) => File('${directory.path}/$name');

  VaultRevision revision(int number) => VaultRevision(
    number,
    settings: AppSettings(lockAfter: Duration(seconds: number)),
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

  test('leaves a later version as it is and never reads past it', () async {
    final newer = jsonEncode({
      ...jsonDecode(revision(2).encode()) as Map<String, Object?>,
      'version': 2,
    });
    final older = file('vaults.copy.json').readAsStringSync();
    file('vaults.json').writeAsStringSync(newer);
    // The copy still reads, but never stands in for the newer main file.
    await expectLater(repository.load(), throwsA(AppError.newerVersion));
    await expectLater(
      repository.save(revision(2)),
      throwsA(AppError.newerVersion),
    );
    expect(file('vaults.json').readAsStringSync(), newer);
    expect(file('vaults.copy.json').readAsStringSync(), older);
    // Past a damaged main file, a newer copy stops loading the same way.
    file('vaults.json').writeAsStringSync('damaged');
    file('vaults.copy.json').writeAsStringSync(newer);
    await expectLater(repository.load(), throwsA(AppError.newerVersion));
    final names = directory.listSync().map((e) => e.uri.pathSegments.last);
    expect(names.where((name) => name.startsWith('unreadable-')), isEmpty);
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
