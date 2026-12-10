import 'dart:js_interop';

import 'package:authenticator/utils/kdf/key_derivation.dart';

// The web worker behind `background_kdf_web.dart`. Build it with
// `dart compile js -O2 tool/kdf_worker.dart -o web/kdf-worker.js`.

@JS('onmessage')
external set _onMessage(JSFunction callback);

@JS('postMessage')
external void _postMessage(JSAny? message);

extension type _Message(JSObject _) implements JSObject {
  external JSArray<JSAny> get data;
}

int _int(JSAny value) => (value as JSNumber).toDartInt;

void main() {
  _onMessage = ((_Message event) {
    try {
      final values = event.data.toDart;
      final key = deriveKey((
        kind: KdfKind.values[_int(values[0])],
        secret: (values[1] as JSUint8Array).toDart,
        salt: (values[2] as JSUint8Array).toDart,
        cost: (_int(values[3]), _int(values[4]), _int(values[5])),
        length: _int(values[6]),
      ));
      _postMessage(key.toJS);
    } catch (_) {
      _postMessage(null);
    }
  }).toJS;
}
