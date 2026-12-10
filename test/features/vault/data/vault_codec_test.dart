import 'dart:convert';

import 'package:authenticator/features/accounts/domain/account.dart';
import 'package:authenticator/features/accounts/domain/account_merge.dart';
import 'package:authenticator/features/accounts/domain/otpauth.dart';
import 'package:authenticator/features/vault/data/vault_codec.dart';
import 'package:authenticator/shared/errors.dart';
import 'package:flutter_test/flutter_test.dart';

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
  final deletedAt = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  final VaultPayload payload = (
    accounts: [totp, hotp],
    deleted: {fingerprint},
    trash: [(account: trashed, deletedAt: deletedAt)],
  );

  test('round-trips accounts, deletion records and the trash', () {
    final text = VaultCodec.encode(payload);
    final read = VaultCodec.decode(text);
    expect(VaultCodec.encode(read), text);
    expect([for (final a in read.accounts) a.id], [totp.id, hotp.id]);
    expect(read.deleted, {fingerprint});
    expect(read.trash.single.account.id, trashed.id);
    expect(read.trash.single.deletedAt, deletedAt);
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
    expect(
      () => VaultCodec.encode((
        accounts: [unusable],
        deleted: const {},
        trash: const [],
      )),
      throwsStateError,
    );
    expect(
      () => VaultCodec.encode((
        accounts: [totp, totp],
        deleted: const {},
        trash: const [],
      )),
      throwsStateError,
    );
  });

  test('round-trips an empty vault', () {
    final read = VaultCodec.decode(VaultCodec.encode(VaultCodec.empty));
    expect(read.accounts, isEmpty);
    expect(read.deleted, isEmpty);
    expect(read.trash, isEmpty);
  });

  test('rejects a damaged document as a whole', () {
    Map<String, Object?> json() =>
        jsonDecode(VaultCodec.encode(payload)) as Map<String, Object?>;
    final account = totp.toJson();
    final item = {'account': account, 'deletedAt': 0};
    final cases = <String, Object?>{
      'not JSON': '{',
      'a list': '[]',
      'version 2': {...json(), 'version': 2},
      'no trash': json()..remove('trash'),
      'repeated account': {
        ...json(),
        'accounts': [account, account],
      },
      'repeated trash item': {
        ...json(),
        'trash': [item, item],
      },
      'unusable account': {
        ...json(),
        'accounts': [
          {...account, 'digits': 9},
        ],
      },
      'bad fingerprint': {
        ...json(),
        'deleted': ['abc'],
      },
      'repeated fingerprint': {
        ...json(),
        'deleted': [fingerprint, fingerprint],
      },
      'negative time': {
        ...json(),
        'trash': [
          {...item, 'deletedAt': -1},
        ],
      },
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
