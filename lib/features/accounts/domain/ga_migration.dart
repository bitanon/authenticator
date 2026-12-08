import 'dart:convert';
import 'dart:typed_data';

import 'package:hashlib/codecs.dart' show toBase32;

import 'account.dart';
import 'otpauth.dart';
import 'proto_reader.dart';

/// Decodes Google Authenticator export payloads
/// (`otpauth-migration://offline?data=<base64>`) into [Account]s.
///
/// The payload is a protobuf `MigrationPayload { repeated OtpParameters
/// otp_parameters = 1; ... }`. We hand-parse the wire format (no codegen).
class GoogleAuthMigration {
  GoogleAuthMigration._();

  /// Returns the TOTP accounts contained in a migration URI, or [] if none.
  static List<Account> parseUri(String raw) {
    final Uri uri;
    try {
      uri = Uri.parse(raw.trim());
    } catch (_) {
      return const [];
    }
    if (uri.scheme.toLowerCase() != 'otpauth-migration') return const [];
    final data = uri.queryParameters['data'];
    if (data == null || data.isEmpty) return const [];
    final Uint8List bytes;
    try {
      bytes = base64.decode(base64.normalize(data));
    } catch (_) {
      return const [];
    }
    try {
      return _parsePayload(bytes);
    } on FormatException {
      return const [];
    }
  }

  static List<Account> _parsePayload(Uint8List bytes) {
    final reader = ProtoReader(bytes);
    final accounts = <Account>[];
    var index = 0;
    while (!reader.isAtEnd) {
      final tag = reader.readVarint();
      final field = tag >> 3;
      final wire = tag & 0x7;
      if (field == 1 && wire == 2) {
        final sub = reader.readLengthDelimited();
        final a = _parseOtpParameters(sub, index);
        if (a != null) {
          accounts.add(a);
          index++;
        }
      } else {
        reader.skip(wire);
      }
    }
    return accounts;
  }

  static Account? _parseOtpParameters(Uint8List bytes, int index) {
    final reader = ProtoReader(bytes);
    List<int>? secret;
    String name = '';
    String issuer = '';
    int algorithm = 1; // SHA1
    int digits = 1; // SIX
    int type = 2; // TOTP
    while (!reader.isAtEnd) {
      final tag = reader.readVarint();
      final field = tag >> 3;
      final wire = tag & 0x7;
      switch (field) {
        case 1:
          secret = reader.readLengthDelimited();
          break;
        case 2:
          name = utf8.decode(
            reader.readLengthDelimited(),
            allowMalformed: true,
          );
          break;
        case 3:
          issuer = utf8.decode(
            reader.readLengthDelimited(),
            allowMalformed: true,
          );
          break;
        case 4:
          algorithm = reader.readVarint();
          break;
        case 5:
          digits = reader.readVarint();
          break;
        case 6:
          type = reader.readVarint();
          break;
        default:
          reader.skip(wire);
      }
    }
    if (secret == null || secret.isEmpty) return null;
    if (type != 2) return null; // only TOTP

    // A GA "name" is often "Issuer:account".
    var label = name;
    if (issuer.isEmpty && name.contains(':')) {
      final parts = name.split(':');
      issuer = parts.first.trim();
      label = parts.sublist(1).join(':').trim();
    }
    if (issuer.isEmpty) issuer = name.isEmpty ? 'Account' : name;

    final algoStr = algorithm == 2
        ? 'SHA-256'
        : algorithm == 3
        ? 'SHA-512'
        : 'SHA-1';

    return Account(
      id: 'ga${DateTime.now().microsecondsSinceEpoch}_$index',
      issuer: issuer,
      label: label.isEmpty ? issuer : label,
      secret: toBase32(secret, padding: false),
      logo: issuer.toLowerCase(),
      color: OtpAuth.colorForIssuer(issuer),
      period: 30,
      digits: digits == 2 ? 8 : 6,
      algorithm: algoStr,
    );
  }
}
