import 'dart:convert';
import 'dart:typed_data';

/// Reads the protobuf wire format: varints and length-delimited fields.
class ProtoReader {
  ProtoReader(this._bytes);

  final Uint8List _bytes;
  int _pos = 0;

  bool get isAtEnd => _pos >= _bytes.length;

  /// Reads a varint with arithmetic rather than bit shifts, so values up to
  /// 2^53 stay exact on the web. Larger values are only ever skipped.
  int readVarint() {
    var result = 0;
    var scale = 1;
    for (var i = 0; i < 10; i++) {
      if (_pos >= _bytes.length) {
        throw const FormatException('Truncated varint');
      }
      final byte = _bytes[_pos++];
      result += (byte & 0x7F) * scale;
      if (byte < 0x80) return result;
      scale *= 128;
    }
    throw const FormatException('Invalid varint');
  }

  /// Compares the length with what is left rather than adding it to the
  /// position, so a huge length can't overflow past the check.
  Uint8List readBytes() {
    final length = readVarint();
    if (length < 0 || length > _bytes.length - _pos) {
      throw const FormatException('Invalid length');
    }
    final out = Uint8List.sublistView(_bytes, _pos, _pos + length);
    _pos += length;
    return out;
  }

  String readString() => utf8.decode(readBytes(), allowMalformed: true);

  /// Skips a field of the given wire type.
  void skip(int wire) {
    switch (wire) {
      case 0:
        readVarint();
      case 1:
        _pos += 8;
      case 2:
        readBytes();
      case 5:
        _pos += 4;
      default:
        throw const FormatException('Invalid wire type');
    }
    if (_pos > _bytes.length) throw const FormatException('Truncated field');
  }
}

/// Writes the protobuf wire format.
class ProtoWriter {
  final _out = BytesBuilder(copy: false);

  /// Writes a non-negative whole number.
  void varint(int field, int value) {
    _key(field, 0);
    _varint(value);
  }

  void bytes(int field, List<int> value) {
    _key(field, 2);
    _varint(value.length);
    _out.add(value);
  }

  void string(int field, String value) => bytes(field, utf8.encode(value));

  Uint8List takeBytes() => _out.takeBytes();

  void _key(int field, int wire) => _varint(field * 8 + wire);

  void _varint(int value) {
    var rest = value;
    while (rest >= 0x80) {
      _out.addByte(rest % 128 + 0x80);
      rest ~/= 128;
    }
    _out.addByte(rest);
  }
}
