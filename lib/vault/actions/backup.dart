import '../../shared/errors.dart';
import '../model/backup_marks.dart';
import '../session/session_controller.dart';
import '../storage/backup_bundle.dart';

/// The text of a backup file and when it was made.
typedef BackupText = ({String text, DateTime madeAt});

/// Making backups, and the reminder to make one. A backup holds every
/// vault, archived ones included, and opens with the passphrase.
class BackupActions {
  BackupActions(this.session, this.now);

  final SessionController session;
  final DateTime Function() now;

  /// Every vault, sealed as a backup under the app's key. The result is
  /// opened again before it is returned.
  Future<BackupText> export() => session.withSession((open) async {
    final vaults = open.data.vaults;
    if (vaults.isEmpty) {
      throw const AppError.invalidInput('There are no vaults to back up.');
    }
    return (
      text: BackupBundle.seal(vaults, open.key, open.salt),
      madeAt: now(),
    );
  });

  /// Records that a backup made at [time] was saved, even when the app
  /// locked meanwhile: the file holds the vaults as they were then.
  Future<void> markBackedUp(DateTime time) =>
      _mark((marks) => marks.withSavedAt(time));

  /// Hides the backup reminder until something changes again.
  Future<void> dismissReminder() =>
      _mark((marks) => marks.withDismissedAt(now()));

  Future<void> _mark(BackupMarks Function(BackupMarks marks) change) {
    final store = session.store;
    return store.queue(() async {
      await store.commit(backup: change(store.backup));
      session.changed();
    });
  }
}
