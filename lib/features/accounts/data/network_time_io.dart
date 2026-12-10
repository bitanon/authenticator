import 'dart:io';

import 'package:flutter/services.dart';

import '../domain/code_time.dart';

const _channel = MethodChannel('dev.bitanon.authenticator/time');

/// Network time minus the device clock, from time the system already has,
/// with no request: Android 13 and later. Null elsewhere, or when the system
/// has no network time yet.
Future<Duration?> systemTimeOffset() async {
  if (!Platform.isAndroid) return null;
  try {
    final asked = DateTime.now();
    final watch = Stopwatch()..start();
    final millis = await _channel.invokeMethod<int>('networkTime');
    if (millis == null) return null;
    // The system read its time somewhere in the call: take the middle.
    final device = asked.add(watch.elapsed ~/ 2);
    return Duration(milliseconds: millis - device.millisecondsSinceEpoch);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

/// Network time minus the device clock, from the `Date` header of
/// cloudflare.com over HTTPS, so nobody on the network can fake it. The
/// request carries no cookies and no user agent. Null when offline.
Future<Duration?> remoteTimeOffset() async {
  final client = HttpClient()
    ..userAgent = null
    ..connectionTimeout = const Duration(seconds: 5);
  try {
    final request = await client.headUrl(Uri.https('cloudflare.com'));
    request.followRedirects = false;
    // The connection is open now, so the round trip below is the request.
    // A stopwatch times it, unaffected by changes to the device clock.
    final sent = DateTime.now();
    final watch = Stopwatch()..start();
    final response = await request.close().timeout(
      const Duration(seconds: 5),
    );
    final roundTrip = watch.elapsed;
    await response.drain<void>();
    return offsetFromHttpDate(
      response.headers.value(HttpHeaders.dateHeader),
      age: response.headers.value(HttpHeaders.ageHeader),
      sent: sent,
      roundTrip: roundTrip,
    );
  } catch (_) {
    return null; // Offline, or the server didn't answer in time.
  } finally {
    client.close(force: true);
  }
}
