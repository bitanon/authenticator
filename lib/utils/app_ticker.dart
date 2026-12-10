import 'dart:async';

import 'package:flutter/foundation.dart';

/// One app-wide heartbeat that drives every live code and countdown, rather
/// than a timer per widget.
class AppTicker {
  AppTicker._() {
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      tick.value++;
    });
  }

  static final AppTicker instance = AppTicker._();

  final ValueNotifier<int> tick = ValueNotifier<int>(0);
  late final Timer _timer;

  void dispose() => _timer.cancel();
}

/// The heartbeat, five times a second.
ValueListenable<int> get appTick => AppTicker.instance.tick;
