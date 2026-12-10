import 'package:material_ui/material_ui.dart' show ThemeMode, immutable;

/// The app's version. Keep it in step with `version` in pubspec.yaml.
const appVersion = '1.0.0';

/// Preferences kept with the vault catalog on this device.
@immutable
class AppSettings {
  const AppSettings({
    this.theme = ThemeMode.system,
    this.lockAfter = defaultLockAfter,
    this.lockOnLeave = false,
  });

  /// The choices for [lockAfter].
  static const lockChoices = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
  ];

  static const defaultLockAfter = Duration(minutes: 2);

  final ThemeMode theme;

  /// How long an open vault stays open while the app is idle or in the
  /// background.
  final Duration lockAfter;

  /// Whether to lock as soon as the app is hidden.
  final bool lockOnLeave;

  AppSettings copyWith({
    ThemeMode? theme,
    Duration? lockAfter,
    bool? lockOnLeave,
  }) => AppSettings(
    theme: theme ?? this.theme,
    lockAfter: lockAfter ?? this.lockAfter,
    lockOnLeave: lockOnLeave ?? this.lockOnLeave,
  );

  Map<String, Object> toJson() => {
    'theme': theme.name,
    'lockAfter': lockAfter.inSeconds,
    'lockOnLeave': lockOnLeave,
  };

  /// Reads stored settings. Anything missing or unknown keeps its default.
  static AppSettings fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const AppSettings();
    final seconds = json['lockAfter'];
    final onLeave = json['lockOnLeave'];
    return AppSettings(
      theme: ThemeMode.values.asNameMap()[json['theme']] ?? ThemeMode.system,
      lockAfter:
          lockChoices
              .where((choice) => choice.inSeconds == seconds)
              .firstOrNull ??
          defaultLockAfter,
      lockOnLeave: onLeave is bool && onLeave,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.theme == theme &&
      other.lockAfter == lockAfter &&
      other.lockOnLeave == lockOnLeave;

  @override
  int get hashCode => Object.hash(theme, lockAfter, lockOnLeave);
}
