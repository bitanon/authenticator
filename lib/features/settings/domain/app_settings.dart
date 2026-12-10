import 'package:material_ui/material_ui.dart' show ThemeMode, immutable;

/// The app's version. Keep it in step with `version` in pubspec.yaml.
const appVersion = '1.0.0';

/// Preferences stored beside the sealed vaults, unencrypted, so they apply
/// while the app is locked.
@immutable
class AppSettings {
  const AppSettings({
    this.theme = ThemeMode.system,
    this.lockAfter = defaultLockAfter,
    this.lockOnLeave = false,
    this.backupReminder = true,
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

  /// How long the app stays unlocked while it is idle or in the
  /// background.
  final Duration lockAfter;

  /// Whether to lock as soon as the app is hidden.
  final bool lockOnLeave;

  /// Whether the app says when something changed since the last backup.
  final bool backupReminder;

  AppSettings copyWith({
    ThemeMode? theme,
    Duration? lockAfter,
    bool? lockOnLeave,
    bool? backupReminder,
  }) => AppSettings(
    theme: theme ?? this.theme,
    lockAfter: lockAfter ?? this.lockAfter,
    lockOnLeave: lockOnLeave ?? this.lockOnLeave,
    backupReminder: backupReminder ?? this.backupReminder,
  );

  Map<String, Object> toJson() => {
    'theme': theme.name,
    'lockAfter': lockAfter.inSeconds,
    'lockOnLeave': lockOnLeave,
    'backupReminder': backupReminder,
  };

  /// Reads stored settings. Anything missing or unknown keeps its default.
  static AppSettings fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const AppSettings();
    final seconds = json['lockAfter'];
    final onLeave = json['lockOnLeave'];
    final reminder = json['backupReminder'];
    return AppSettings(
      theme: ThemeMode.values.asNameMap()[json['theme']] ?? ThemeMode.system,
      lockAfter:
          lockChoices
              .where((choice) => choice.inSeconds == seconds)
              .firstOrNull ??
          defaultLockAfter,
      lockOnLeave: onLeave is bool && onLeave,
      backupReminder: reminder is! bool || reminder,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.theme == theme &&
      other.lockAfter == lockAfter &&
      other.lockOnLeave == lockOnLeave &&
      other.backupReminder == backupReminder;

  @override
  int get hashCode =>
      Object.hash(theme, lockAfter, lockOnLeave, backupReminder);
}
