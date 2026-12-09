import 'dart:convert';
import 'dart:typed_data';

import 'package:hashlib/codecs.dart' show toBase32;

import 'account.dart';
import 'otpauth.dart';
import 'totp.dart';

typedef MigrationPart = ({
  List<Account> accounts,
  int skipped,
  int index,
  int total,
});

/// Decodes Google Authenticator export payloads
/// (`otpauth-migration://offline?data=<base64>`) into [Account]s.
///
/// The payload is a protobuf `MigrationPayload { repeated OtpParameters
/// otp_parameters = 1; ... }`. We hand-parse the wire format (no codegen).
class GoogleAuthMigration {
  GoogleAuthMigration._();

  /// Returns the TOTP accounts contained in a migration URI, or [] if none.
  static List<Account> parseUri(String raw) =>
      parsePart(raw)?.accounts ?? const [];

  static MigrationPart? parsePart(String raw) {
    try {
      final uri = Uri.parse(raw.trim());
      if (uri.scheme.toLowerCase() != 'otpauth-migration') return null;
      final data = uri.queryParameters['data'];
      if (data == null || data.isEmpty) return null;
      return _parsePayload(base64.decode(data));
    } on FormatException {
      return null;
    }
  }

  static MigrationPart _parsePayload(Uint8List bytes) {
    final reader = ProtoReader(bytes);
    final accounts = <Account>[];
    final ids = <String>{};
    var skipped = 0;
    var index = 0;
    var total = 1;
    while (!reader.isAtEnd) {
      final tag = reader.readVarint();
      final field = tag >> 3;
      final wire = tag & 0x7;
      if (field == 1 && wire == 2) {
        final sub = reader.readLengthDelimited();
        final a = _parseOtpParameters(sub);
        if (a != null && ids.add(a.id)) {
          accounts.add(a);
        } else {
          skipped++;
        }
      } else if (field == 3 && wire == 0) {
        total = reader.readVarint();
      } else if (field == 4 && wire == 0) {
        index = reader.readVarint();
      } else {
        reader.skip(wire);
      }
    }
    if (total < 1 || index < 0 || index >= total) {
      throw const FormatException('Invalid QR batch');
    }
    return (accounts: accounts, skipped: skipped, index: index, total: total);
  }

  static Account? _parseOtpParameters(Uint8List bytes) {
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
    if (type != 2 ||
        !const {1, 2, 3}.contains(algorithm) ||
        !const {1, 2}.contains(digits)) {
      return null;
    }

    // A GA "name" is often "Issuer:account".
    var label = name;
    if (issuer.isEmpty && name.contains(':')) {
      final parts = name.split(':');
      issuer = parts.first.trim();
      label = parts.sublist(1).join(':').trim();
    }
    if (issuer.isEmpty) issuer = name.isEmpty ? 'Account' : name;

    return OtpAuth.createAccount(
      issuer: issuer,
      label: label.isEmpty ? issuer : label,
      secret: toBase32(secret, padding: false),
      period: 30,
      digits: digits == 2 ? 8 : 6,
      algorithm: Totp.algorithms[algorithm - 1],
    );
  }
}

/// Minimal protobuf wire-format reader (varint + length-delimited).
class ProtoReader {
  final Uint8List _b;
  int _pos = 0;
  ProtoReader(this._b);

  bool get isAtEnd => _pos >= _b.length;

  int readVarint() {
    int result = 0;
    int shift = 0;
    while (_pos < _b.length) {
      final byte = _b[_pos++];
      result |= (byte & 0x7F) << shift;
      if ((byte & 0x80) == 0) return result;
      if (shift >= 63) throw const FormatException('Invalid varint');
      shift += 7;
    }
    throw const FormatException('Truncated varint');
  }

  Uint8List readLengthDelimited() {
    final len = readVarint();
    final end = _pos + len;
    if (len < 0 || end > _b.length) {
      throw const FormatException('Invalid length');
    }
    final out = Uint8List.sublistView(_b, _pos, end);
    _pos = end;
    return out;
  }

  /// Skips a field of the given wire type.
  void skip(int wire) {
    switch (wire) {
      case 0:
        readVarint();
        break;
      case 1:
        _pos += 8;
        break;
      case 2:
        readLengthDelimited();
        break;
      case 5:
        _pos += 4;
        break;
      default:
        throw const FormatException('Invalid wire type');
    }
    if (_pos > _b.length) throw const FormatException('Truncated field');
  }
}
