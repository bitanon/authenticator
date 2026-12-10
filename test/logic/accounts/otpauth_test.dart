import 'package:authenticator/logic/accounts/otp.dart';
import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/models/account.dart';
import 'package:authenticator/models/otp_rules.dart';
import 'package:authenticator/vault/rules/account_rules.dart';
import 'package:flutter_test/flutter_test.dart';

const _secret = 'JBSWY3DPEHPK3PXP';
const _steamSecret = 'STEAMGUARDTESTSECRETKEY2';

/// What is stored for [account], without its edit time.
Map<String, Object> _stored(Account account) =>
    account.toJson()..remove('updatedAt');

void main() {
  group('parse', () {
    test('reads every TOTP setting', () {
      const raw =
          'otpauth://totp/ACME%20Co:john@example.com?secret=hxdm vjec&'
          'issuer=ACME%20Co&algorithm=SHA256&digits=8&period=60';
      final account = OtpAuth.parse(raw)!;
      expect(account.kind, OtpKind.totp);
      expect(account.issuer, 'ACME Co');
      expect(account.label, 'john@example.com');
      expect(account.secret, 'HXDMVJEC');
      expect(account.algorithm, 'SHA-256');
      expect(account.digits, 8);
      expect(account.period, 60);
      expect(account.counter, 0);
      expect(account.id, accountIdFromQr(raw));
      expect(account.isUsable, isTrue);
    });

    test('fills in defaults and a missing name', () {
      final account = OtpAuth.parse('otpauth://totp/Example?secret=$_secret')!;
      expect(account.issuer, 'Example');
      expect(account.label, 'Example');
      expect(account.algorithm, 'SHA-1');
      expect(account.digits, 6);
      expect(account.period, OtpRules.defaultPeriod);
    });

    test('reads a HOTP counter', () {
      final account = OtpAuth.parse(
        'otpauth://hotp/Counter:bob?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ'
        '&counter=1',
      )!;
      expect(account.kind, OtpKind.hotp);
      expect(account.counter, 1);
      expect(Otp.current(account), '287082');
    });

    test('reads both forms of Steam account', () {
      final steam = OtpAuth.parse(
        'otpauth://steam/Steam:gamer?secret=$_steamSecret&issuer=Steam',
      )!;
      final encoder = OtpAuth.parse(
        'otpauth://totp/Steam:gamer?secret=$_steamSecret&issuer=Steam'
        '&encoder=steam&digits=5',
      )!;
      for (final account in [steam, encoder]) {
        expect(account.kind, OtpKind.steam);
        expect(account.digits, OtpRules.steamDigits);
        expect(account.algorithm, 'SHA-1');
        expect(account.label, 'gamer');
      }
    });

    test('rejects what the app cannot use', () {
      const rejected = [
        'https://example.com/?secret=$_secret',
        'otpauth://totp/x',
        'otpauth://totp/x?secret=',
        'otpauth://totp/x?secret=1234',
        'otpauth://totp/x?secret=$_secret&digits=9',
        'otpauth://totp/x?secret=$_secret&digits=six',
        'otpauth://totp/x?secret=$_secret&algorithm=MD5',
        'otpauth://totp/x?secret=$_secret&period=0',
        'otpauth://hotp/x?secret=$_secret&counter=-1',
        'otpauth://motp/x?secret=$_secret',
        'otpauth://totp/%FF?secret=$_secret',
        'otpauth://totp/x?secret=$_secret&issuer=%FF',
        'not a link',
        '',
      ];
      for (final raw in rejected) {
        expect(OtpAuth.parse(raw), isNull, reason: raw);
      }
    });
  });

  group('setupUri', () {
    final accounts = [
      OtpAuth.createAccount(
        kind: OtpKind.totp,
        issuer: 'Acme: Cloud & Co',
        label: 'me+1@example.com',
        secret: _secret,
        algorithm: 'SHA-512',
        digits: 7,
        period: 45,
      ),
      OtpAuth.createAccount(
        kind: OtpKind.hotp,
        issuer: 'Bank',
        label: 'card ending 1234',
        secret: _secret,
        digits: 8,
        counter: 1 << 40,
      ),
      OtpAuth.createAccount(
        kind: OtpKind.steam,
        issuer: 'Steam',
        label: 'gamer',
        secret: _steamSecret,
      ),
    ];

    test('parses back to the same account and ID', () {
      for (final account in accounts) {
        final parsed = OtpAuth.parse(OtpAuth.setupUri(account).toString())!;
        expect(parsed.id, account.id);
        expect(_stored(parsed), _stored(account));
      }
    });

    test('writes only the secret and issuer for Steam', () {
      final uri = OtpAuth.setupUri(accounts.last);
      expect(uri.host, 'steam');
      expect(uri.queryParameters.keys, unorderedEquals(['secret', 'issuer']));
    });

    test('writes the counter for HOTP and the period for TOTP', () {
      expect(OtpAuth.setupUri(accounts[0]).queryParameters, {
        'secret': _secret,
        'issuer': 'Acme: Cloud & Co',
        'algorithm': 'SHA512',
        'digits': '7',
        'period': '45',
      });
      final hotp = OtpAuth.setupUri(accounts[1]).queryParameters;
      expect(hotp['counter'], '${1 << 40}');
      expect(hotp.containsKey('period'), isFalse);
    });
  });

  group('createAccount', () {
    Account create({
      OtpKind kind = OtpKind.totp,
      String issuer = 'Issuer',
      String label = 'label',
      String? qrContent,
    }) => OtpAuth.createAccount(
      kind: kind,
      issuer: issuer,
      label: label,
      secret: 'jbsw y3dp ehpk 3pxp',
      algorithm: 'SHA-256',
      digits: 8,
      period: 60,
      counter: 5,
      qrContent: qrContent,
    );

    test('cleans names and the secret', () {
      final account = create(issuer: ' Bad\nName ', label: '\tme');
      expect(account.issuer, 'Bad Name');
      expect(account.label, 'me');
      expect(account.secret, _secret);
      expect(create(issuer: '', label: 'Solo').issuer, 'Solo');
      expect(create(issuer: 'Solo', label: '').label, 'Solo');
      expect(create(issuer: ' ', label: '').issuer, 'Account');
    });

    test('keeps only the settings each kind uses', () {
      final totp = create();
      expect((totp.period, totp.counter), (60, 0));
      final hotp = create(kind: OtpKind.hotp);
      expect((hotp.period, hotp.counter), (OtpRules.defaultPeriod, 5));
      final steam = create(kind: OtpKind.steam);
      expect(
        (steam.algorithm, steam.digits, steam.period, steam.counter),
        ('SHA-1', OtpRules.steamDigits, OtpRules.defaultPeriod, 0),
      );
      for (final account in [totp, hotp, steam]) {
        expect(account.isUsable, isTrue, reason: account.kind.name);
      }
    });

    test('gives the same ID to the same setup', () {
      const uri = 'otpauth://totp/Example:me?secret=JBSWY3DPEHPK3PXP';
      expect(OtpAuth.parse('$uri\n')!.id, OtpAuth.parse(uri)!.id);
      expect(create().id, create().id);
      expect(create(label: 'other').id, isNot(create().id));
      expect(create(qrContent: 'scanned').id, accountIdFromQr('scanned'));
    });
  });

  group('fromFields', () {
    Account? read({Object? kind = 'totp', Object? digits, Object? algo}) =>
        OtpAuth.fromFields(
          kind: kind,
          issuer: 'Issuer',
          label: 'label',
          secret: _secret,
          algorithm: algo,
          digits: digits,
        );

    test('accepts any case of kind and algorithm', () {
      expect(read(kind: 'TOTP')?.kind, OtpKind.totp);
      expect(read(kind: 'Steam')?.kind, OtpKind.steam);
      expect(read(algo: 'sha256')?.algorithm, 'SHA-256');
      expect(read(algo: 'SHA-512')?.algorithm, 'SHA-512');
    });

    test('rejects missing, mistyped or unsupported values', () {
      expect(read(kind: null), isNull);
      expect(read(kind: 1), isNull);
      expect(read(kind: 'motp'), isNull);
      expect(read(digits: '6'), isNull);
      expect(read(digits: 9), isNull);
      expect(read(algo: 'MD5'), isNull);
      expect(read(algo: 1), isNull);
    });
  });

  test('splitLabel prefers the given issuer', () {
    expect(OtpAuth.splitLabel('Issuer:acct', ''), ('Issuer', 'acct'));
    expect(OtpAuth.splitLabel('acct', 'Issuer'), ('Issuer', 'acct'));
    expect(OtpAuth.splitLabel('Other:acct', 'Issuer'), ('Issuer', 'acct'));
    expect(OtpAuth.splitLabel('Issuer: acct', 'Issuer'), ('Issuer', 'acct'));
    expect(OtpAuth.splitLabel('a:b:c', ''), ('a', 'b:c'));
    expect(OtpAuth.splitLabel('a:b:c', 'a:b'), ('a:b', 'c'));
  });

  test('normalizeAlgorithm', () {
    expect(OtpAuth.normalizeAlgorithm('sha1'), 'SHA-1');
    expect(OtpAuth.normalizeAlgorithm('SHA-256'), 'SHA-256');
    expect(OtpAuth.normalizeAlgorithm('Sha512'), 'SHA-512');
    expect(OtpAuth.normalizeAlgorithm('md5'), isNull);
  });
}
