import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('Worker')
extension type _Worker._(JSObject _) implements JSObject {
  external factory _Worker(String url);
  external set onmessage(JSFunction callback);
  external set onerror(JSFunction callback);
  external void postMessage(JSArray<JSUint8Array> data);
  external void terminate();
}

extension type _Message(JSObject _) implements JSObject {
  external JSAny? get data;
}

Future<Uint8List> deriveKeyInBackground(
  List<int> credential,
  List<int> salt,
) async {
  final worker = _Worker('vault-kdf.js');
  final result = Completer<Uint8List>();
  worker.onmessage = ((_Message event) {
    final value = event.data;
    if (value != null && value.isA<JSUint8Array>()) {
      result.complete((value as JSUint8Array).toDart);
    } else {
      result.completeError(StateError('Could not derive vault key'));
    }
  }).toJS;
  worker.onerror = (() {
    if (!result.isCompleted) {
      result.completeError(StateError('Vault key worker unavailable'));
    }
  }).toJS;
  try {
    worker.postMessage(
      [
        Uint8List.fromList(credential).toJS,
        Uint8List.fromList(salt).toJS,
      ].toJS,
    );
    return await result.future.timeout(const Duration(minutes: 1));
  } finally {
    worker.terminate();
  }
}
