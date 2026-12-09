import 'dart:typed_data';

import 'package:hashlib/hashlib.dart';

Uint8List deriveVaultKey((List<int>, List<int>) input) => Uint8List.fromList(
  argon2id(
    input.$1,
    input.$2,
    hashLength: 32,
    security: const Argon2Security('Bitanon vault v2', m: 65536, t: 3, p: 1),
  ).bytes,
);
