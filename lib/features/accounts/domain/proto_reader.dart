import 'dart:typed_data';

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
  }
}
