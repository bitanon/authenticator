import 'package:material_ui/material_ui.dart' show immutable;

import 'vault_record.dart';

/// When a backup was last saved, and when the backup reminder was last
/// dismissed. They are stored unencrypted beside the vaults, so recording
/// one doesn't seal every vault again. They say when, never what.
@immutable
class BackupMarks {
  const BackupMarks({this.savedAt, this.dismissedAt});

  static const none = BackupMarks();

  final DateTime? savedAt;
  final DateTime? dismissedAt;

  BackupMarks withSavedAt(DateTime time) =>
      BackupMarks(savedAt: time, dismissedAt: dismissedAt);

  BackupMarks withDismissedAt(DateTime time) =>
      BackupMarks(savedAt: savedAt, dismissedAt: time);

  /// Whether vaults that changed at [changedAt] changed since the last
  /// backup, and since the reminder was last dismissed.
  bool needsBackup(DateTime? changedAt) {
    if (changedAt == null) return false;
    return [savedAt, dismissedAt].nonNulls.every(changedAt.isAfter);
  }

  Map<String, Object?> toJson() => {
    'savedAt': savedAt?.millisecondsSinceEpoch,
    'dismissedAt': dismissedAt?.millisecondsSinceEpoch,
  };

  /// Reads stored marks. Anything missing or invalid is no mark.
  static BackupMarks fromJson(Object? json) {
    if (json is! Map<String, Object?>) return none;
    return BackupMarks(
      savedAt: storedTime(json['savedAt']),
      dismissedAt: storedTime(json['dismissedAt']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BackupMarks &&
      other.savedAt == savedAt &&
      other.dismissedAt == dismissedAt;

  @override
  int get hashCode => Object.hash(savedAt, dismissedAt);
}
