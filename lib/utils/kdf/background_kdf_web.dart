import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'key_derivation.dart';

@JS('Worker')
extension type _Worker._(JSObject _) implements JSObject {
  external factory _Worker(String url);
  external set onmessage(JSFunction callback);
  external set onerror(JSFunction callback);
  external void postMessage(JSArray<JSAny> data);
  external void terminate();
}

extension type _Message(JSObject _) implements JSObject {
  external JSAny? get data;
}

/// Runs [request] in a web worker built from `tool/kdf_worker.dart`, since
/// `compute` runs on the page's own thread on the web.
Future<Uint8List> deriveKeyInBackground(KdfRequest request) async {
  final worker = _Worker('kdf-worker.js');
  final result = Completer<Uint8List>();
  worker.onmessage = ((_Message event) {
    final value = event.data;
    if (value != null && value.isA<JSUint8Array>()) {
      result.complete((value as JSUint8Array).toDart);
    } else {
      result.completeError(StateError('Could not derive the key'));
    }
  }).toJS;
  worker.onerror = (() {
    if (!result.isCompleted) {
      result.completeError(StateError('Key worker unavailable'));
    }
  }).toJS;
  final (a, b, c) = request.cost;
  try {
    worker.postMessage(
      <JSAny>[
        request.kind.index.toJS,
        Uint8List.fromList(request.secret).toJS,
        Uint8List.fromList(request.salt).toJS,
        a.toJS,
        b.toJS,
        c.toJS,
        request.length.toJS,
      ].toJS,
    );
    return await result.future.timeout(const Duration(minutes: 2));
  } finally {
    worker.terminate();
  }
}
