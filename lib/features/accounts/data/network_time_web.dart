import 'dart:js_interop';

import '../domain/code_time.dart';

@JS('fetch')
external JSPromise<_Response> _fetch(String url, _RequestInit init);

@JS('document.baseURI')
external String get _baseUri;

extension type _RequestInit._(JSObject _) implements JSObject {
  external factory _RequestInit({String method, String cache});
}

extension type _Response(JSObject _) implements JSObject {
  external _Headers get headers;
}

extension type _Headers(JSObject _) implements JSObject {
  external String? get(String name);
}

/// Network time minus the device clock, from the `Date` header of the server
/// that serves the app, which already sees every visit. Null when it can't
/// be reached.
Future<Duration?> systemTimeOffset() async {
  try {
    final sent = DateTime.now();
    final watch = Stopwatch()..start();
    final response = await _fetch(
      _baseUri,
      _RequestInit(method: 'HEAD', cache: 'no-store'),
    ).toDart;
    return offsetFromHttpDate(
      response.headers.get('date'),
      age: response.headers.get('age'),
      sent: sent,
      roundTrip: watch.elapsed,
    );
  } catch (_) {
    return null;
  }
}

/// The web build asks no other server, so its policy stays strict.
Future<Duration?> remoteTimeOffset() async => null;
