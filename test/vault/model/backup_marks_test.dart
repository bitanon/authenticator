import 'package:authenticator/vault/model/backup_marks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t1 = DateTime(2026, 1, 1);
  final t2 = DateTime(2026, 1, 2);
  final t3 = DateTime(2026, 1, 3);

  test('a backup is needed after a change nobody saved or dismissed', () {
    BackupMarks marks({DateTime? saved, DateTime? off}) =>
        BackupMarks(savedAt: saved, dismissedAt: off);
    expect(marks().needsBackup(null), isFalse);
    expect(marks().needsBackup(t1), isTrue);
    expect(marks(saved: t1).needsBackup(t1), isFalse);
    expect(marks(saved: t2).needsBackup(t1), isFalse);
    expect(marks(saved: t1).needsBackup(t2), isTrue);
    expect(marks(saved: t1, off: t3).needsBackup(t2), isFalse);
    expect(marks(saved: t1, off: t2).needsBackup(t3), isTrue);
  });

  test('round-trips, and reads anything else as no mark', () {
    final marks = BackupMarks(savedAt: t1, dismissedAt: t2);
    expect(BackupMarks.fromJson(marks.toJson()), marks);
    expect(BackupMarks.fromJson(null), BackupMarks.none);
    expect(BackupMarks.fromJson('2026'), BackupMarks.none);
    expect(
      BackupMarks.fromJson({'savedAt': 'soon', 'dismissedAt': -1e300}),
      BackupMarks.none,
    );
  });

  test('each mark changes on its own', () {
    final marks = BackupMarks.none.withSavedAt(t1).withDismissedAt(t2);
    expect(marks, BackupMarks(savedAt: t1, dismissedAt: t2));
    expect(marks.withSavedAt(t3).dismissedAt, t2);
  });
}
