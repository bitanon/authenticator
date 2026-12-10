import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:authenticator/features/accounts/domain/account.dart';
import 'package:authenticator/features/accounts/domain/account_merge.dart';
import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/features/vault/data/vault_codec.dart';
import 'package:authenticator/features/vault/data/vault_crypto.dart';
import 'package:authenticator/features/vault/domain/vault.dart';
import 'package:authenticator/features/vault/domain/vault_data.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/known_answers.dart';

Account _account(String qr, {OtpKind kind = OtpKind.totp}) =>
    OtpAuth.createAccount(
      kind: kind,
      issuer: qr,
      label: qr,
      secret: 'JBSWY3DPEHPK3PXP',
      qrContent: qr,
    );

void main() {
  final totp = _account('a');
  final hotp = _account('b', kind: OtpKind.hotp);
  final trashed = _account('c', kind: OtpKind.steam);
  final fingerprint = accountCredentialFingerprint(trashed);
  final t1 = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  final t2 = DateTime.fromMillisecondsSinceEpoch(1700000500000);
  final work = Vault(VaultRecord(id: 'work', name: 'Work', createdAt: t1), (
    accounts: [totp, hotp],
    deleted: {fingerprint},
    trash: [(account: trashed, deletedAt: t2)],
  ));
  final home = Vault(
    VaultRecord(id: 'home', name: 'Home', createdAt: t1, archivedAt: t2),
    emptyContents,
  );
  final data = VaultData(vaults: [work, home], changedAt: t2, backedUpAt: t1);

  test('round-trips vaults, accounts, deletion records and the trash', () {
    final text = VaultCodec.encode(data);
    final read = VaultCodec.decode(text);
    expect(VaultCodec.encode(read), text);
    expect([for (final v in read.vaults) v.record], [work.record, home.record]);
    final contents = read.vaults.first.contents;
    expect([for (final a in contents.accounts) a.id], [totp.id, hotp.id]);
    expect(contents.deleted, {fingerprint});
    expect(contents.trash.single.account.id, trashed.id);
    expect(contents.trash.single.deletedAt, t2);
    expect(
      (read.changedAt, read.backedUpAt, read.reminderDismissedAt),
      (
        t2,
        t1,
        null,
      ),
    );
  });

  test('round-trips no vaults', () {
    expect(
      VaultCodec.decode(VaultCodec.encode(VaultData.empty)).vaults,
      isEmpty,
    );
  });

  test('never encodes what it would refuse to read', () {
    final unusable = Account(
      id: totp.id,
      issuer: 'x',
      label: 'x',
      secret: totp.secret,
      color: totp.color,
      digits: 9,
    );
    for (final accounts in [
      [unusable],
      [totp, totp],
    ]) {
      final vault = work.withContents((
        accounts: accounts,
        deleted: const {},
        trash: const [],
      ));
      expect(
        () => VaultCodec.encode(VaultData(vaults: [vault])),
        throwsStateError,
      );
    }
    expect(
      () => VaultCodec.encode(VaultData(vaults: [work, work])),
      throwsStateError,
    );
  });

  test('opens the vaults sealed outside Dart', () {
    final blob = File('test/fixtures/formats/vaults.txt').readAsStringSync();
    final opened = VaultCrypto.open(
      blob,
      Uint8List.fromList(knownKey),
      expectedId: VaultCrypto.dataId,
    );
    expect(opened.salt, knownSalt);
    final read = VaultCodec.decode(opened.json);
    expect(read.changedAt, DateTime.fromMillisecondsSinceEpoch(1700000001000));
    expectKnownVault(read.vaults.single);
  });

  test('rejects a damaged document as a whole', () {
    Map<String, Object?> json() =>
        jsonDecode(VaultCodec.encode(data)) as Map<String, Object?>;
    Map<String, Object?> vault() =>
        (json()['vaults']! as List<Object?>).first! as Map<String, Object?>;
    final account = totp.toJson();
    final item = {'account': account, 'deletedAt': 0};
    Map<String, Object?> withVault(Map<String, Object?> changed) => {
      ...json(),
      'vaults': [changed],
    };
    final cases = <String, Object?>{
      'not JSON': '{',
      'a list': '[]',
      'version 2': {...json(), 'version': 2},
      'no changedAt': json()..remove('changedAt'),
      'odd changedAt': {...json(), 'changedAt': 'today'},
      'repeated vault': {
        ...json(),
        'vaults': [vault(), vault()],
      },
      'too many vaults': {
        ...json(),
        'vaults': [
          for (var i = 0; i <= VaultData.maxVaults; i++)
            {...vault(), 'id': 'v$i'},
        ],
      },
      'bad vault record': withVault({...vault(), 'id': 'Work'}),
      'no trash': withVault(vault()..remove('trash')),
      'repeated account': withVault({
        ...vault(),
        'accounts': [account, account],
      }),
      'repeated trash item': withVault({
        ...vault(),
        'trash': [item, item],
      }),
      'unusable account': withVault({
        ...vault(),
        'accounts': [
          {...account, 'digits': 9},
        ],
      }),
      'bad fingerprint': withVault({
        ...vault(),
        'deleted': ['abc'],
      }),
      'repeated fingerprint': withVault({
        ...vault(),
        'deleted': [fingerprint, fingerprint],
      }),
      'negative time': withVault({
        ...vault(),
        'trash': [
          {...item, 'deletedAt': -1},
        ],
      }),
    };
    cases.forEach((reason, value) {
      final text = value is String ? value : jsonEncode(value);
      expect(
        () => VaultCodec.decode(text),
        throwsA(same(AppError.unsupportedFile)),
        reason: reason,
      );
    });
  });
}
