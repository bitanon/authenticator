import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:hashlib/codecs.dart' show fromBase64, toBase32, toBase64;

import '../../models/account.dart';
import '../../models/otp_rules.dart';
import '../../utils/proto.dart';
import '../../vault/rules/account_rules.dart';
import 'otpauth.dart';

/// One transfer QR code: the accounts it held, how many of its entries
/// couldn't be used, and its place in the batch.
typedef MigrationPart = ({
  List<Account> accounts,
  int skipped,
  int index,
  int total,
});

/// Reads and writes Google Authenticator transfer QR codes,
/// `otpauth-migration://offline?data=...`, which hold a protobuf
/// `MigrationPayload`. Its enums count from 1: SHA1, SHA256 and SHA512 for
/// the algorithm, six and eight for the digits, and HOTP and TOTP for the
/// type.
abstract final class GoogleAuthMigration {
  /// Accounts per QR code, which keeps each code easy to scan.
  static const perCode = 10;

  static MigrationPart? parsePart(String raw) {
    try {
      final uri = Uri.parse(raw.trim());
      if (uri.scheme.toLowerCase() != 'otpauth-migration') return null;
      // A plus sign that wasn't escaped reads as a space in a query.
      final data = uri.queryParameters['data']?.replaceAll(' ', '+');
      if (data == null || data.isEmpty) return null;
      return _payload(fromBase64(data));
    } on FormatException {
      return null;
    }
  }

  /// The transfer QR contents for [accounts], [perCode] to a code, and the
  /// accounts Google Authenticator can't hold: Steam accounts, periods other
  /// than 30 seconds, and 7-digit codes.
  static ({List<String> codes, List<Account> skipped}) encode(
    List<Account> accounts,
  ) {
    final held = [
      for (final account in accounts)
        if (fits(account)) account,
    ];
    final total = (held.length + perCode - 1) ~/ perCode;
    final batch = Random.secure().nextInt(0x7FFFFFFF);
    return (
      codes: [
        for (var index = 0; index < total; index++)
          _code(held.skip(index * perCode).take(perCode), index, total, batch),
      ],
      skipped: [
        for (final account in accounts)
          if (!fits(account)) account,
      ],
    );
  }

  /// Whether a transfer code can hold [account].
  static bool fits(Account account) => switch (account.kind) {
    OtpKind.steam => false,
    OtpKind.totp =>
      account.period == OtpRules.defaultPeriod && account.digits != 7,
    OtpKind.hotp => account.digits != 7,
  };

  static String _code(
    Iterable<Account> accounts,
    int index,
    int total,
    int batch,
  ) {
    final payload = ProtoWriter();
    for (final account in accounts) {
      // Names take the "Issuer:account" form, as Google Authenticator keeps
      // them, so an account name with a colon reads back whole.
      final otp = ProtoWriter()
        ..bytes(1, OtpRules.decodeSecret(account.secret)!)
        ..string(2, '${account.issuer}:${account.label}')
        ..string(3, account.issuer)
        ..varint(4, OtpRules.algorithms.indexOf(account.algorithm) + 1)
        ..varint(5, account.digits == 8 ? 2 : 1)
        ..varint(6, account.kind == OtpKind.hotp ? 1 : 2);
      if (account.kind == OtpKind.hotp) otp.varint(7, account.counter);
      payload.bytes(1, otp.takeBytes());
    }
    payload
      ..varint(2, 1)
      ..varint(3, total)
      ..varint(4, index)
      ..varint(5, batch);
    return Uri(
      scheme: 'otpauth-migration',
      host: 'offline',
      queryParameters: {
        'data': toBase64(payload.takeBytes()),
      },
    ).toString();
  }

  static MigrationPart _payload(Uint8List bytes) {
    final reader = ProtoReader(bytes);
    final accounts = <Account>[];
    final ids = <String>{};
    var skipped = 0;
    var index = 0;
    var total = 1;
    while (!reader.isAtEnd) {
      final tag = reader.readVarint();
      switch ((tag >> 3, tag & 7)) {
        case (1, 2):
          if (accounts.length + skipped >= maxImportAccounts) {
            throw const FormatException('Too many accounts');
          }
          final account = _parameters(reader.readBytes());
          if (account != null && ids.add(account.id)) {
            accounts.add(account);
          } else {
            skipped++;
          }
        case (3, 0):
          total = reader.readVarint();
        case (4, 0):
          index = reader.readVarint();
        case (_, final wire):
          reader.skip(wire);
      }
    }
    if (total < 1 || index < 0 || index >= total) {
      throw const FormatException('Invalid QR batch');
    }
    return (accounts: accounts, skipped: skipped, index: index, total: total);
  }

  static Account? _parameters(Uint8List bytes) {
    final reader = ProtoReader(bytes);
    List<int>? secret;
    var name = '';
    var issuer = '';
    var algorithm = 1;
    var digits = 1;
    var type = 2;
    var counter = 0;
    while (!reader.isAtEnd) {
      final tag = reader.readVarint();
      switch ((tag >> 3, tag & 7)) {
        case (1, 2):
          secret = reader.readBytes();
        case (2, 2):
          name = reader.readString();
        case (3, 2):
          issuer = reader.readString();
        case (4, 0):
          algorithm = reader.readVarint();
        case (5, 0):
          digits = reader.readVarint();
        case (6, 0):
          type = reader.readVarint();
        case (7, 0):
          counter = reader.readVarint();
        case (_, final wire):
          reader.skip(wire);
      }
    }
    if (secret == null ||
        secret.isEmpty ||
        algorithm < 1 ||
        algorithm > 3 ||
        digits < 1 ||
        digits > 2 ||
        type < 1 ||
        type > 2) {
      return null;
    }
    // A name is often "Issuer:account".
    final (owner, label) = OtpAuth.splitLabel(name, issuer);
    final account = OtpAuth.createAccount(
      kind: type == 1 ? OtpKind.hotp : OtpKind.totp,
      issuer: owner,
      label: label,
      secret: toBase32(secret, padding: false),
      algorithm: OtpRules.algorithms[algorithm - 1],
      digits: digits == 2 ? 8 : 6,
      counter: counter,
    );
    return account.isUsable ? account : null;
  }
}
