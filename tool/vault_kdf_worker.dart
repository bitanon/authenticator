import 'dart:js_interop';

import 'package:authenticator/features/vault/data/derive_vault_key.dart';

@JS('onmessage')
external set _onMessage(JSFunction callback);

@JS('postMessage')
external void _postMessage(JSAny? message);

extension type _Message(JSObject _) implements JSObject {
  external JSArray<JSUint8Array> get data;
}

void main() {
  _onMessage = ((_Message event) {
    try {
      final values = event.data.toDart;
      _postMessage(deriveVaultKey((values[0].toDart, values[1].toDart)).toJS);
    } catch (_) {
      _postMessage(null);
    }
  }).toJS;
}
