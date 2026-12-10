import 'dart:convert';

import 'package:authenticator/features/settings/domain/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

void main() {
  test('defaults to the system theme and a two-minute lock', () {
    const settings = AppSettings();
    expect(settings.theme, ThemeMode.system);
    expect(settings.lockAfter, const Duration(minutes: 2));
    expect(settings.lockOnLeave, isFalse);
    expect(AppSettings.lockChoices, contains(AppSettings.defaultLockAfter));
  });

  test('round-trips every choice', () {
    for (final theme in ThemeMode.values) {
      for (final lockAfter in AppSettings.lockChoices) {
        for (final lockOnLeave in [true, false]) {
          final settings = AppSettings(
            theme: theme,
            lockAfter: lockAfter,
            lockOnLeave: lockOnLeave,
          );
          final json = jsonDecode(jsonEncode(settings.toJson()));
          expect(AppSettings.fromJson(json), settings);
        }
      }
    }
  });

  test('keeps the default for anything unknown', () {
    final odd = {'theme': 'neon', 'lockAfter': 7, 'lockOnLeave': 'yes'};
    expect(AppSettings.fromJson(odd), const AppSettings());
    expect(AppSettings.fromJson(null), const AppSettings());
  });
}
