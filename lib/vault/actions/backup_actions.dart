import '../../models/app_error.dart';
import '../../models/backup_marks.dart';
import '../session/session_controller.dart';
import '../storage/backup_bundle.dart';
import '../storage/backup_file.dart';

/// The text of a backup file and when it was made.
typedef BackupText = ({String text, DateTime madeAt});

/// Saves [text] where the user chooses, offering [fileName]. Returns false
/// when the user cancels.
typedef SaveBackupFile = Future<bool> Function(
  String text, {
  required String fileName,
});

/// Making backups, and the reminder to make one. A backup holds every
/// vault, archived ones included, and opens with the passphrase.
class BackupActions {
  BackupActions(this.session, this.now, this.saveFile);

  final SessionController session;
  final DateTime Function() now;
  final SaveBackupFile saveFile;

  /// Makes a backup and saves it where the user chooses, without locking
  /// while the save dialog covers the app, then records it for the
  /// reminder. Returns false when the user cancels.
  Future<bool> saveBackup() async {
    final backup = await export();
    final saved = await session.autoLock.whileAway(
      () => saveFile(backup.text, fileName: BackupFile.nameFor(backup.madeAt)),
    );
    if (saved) await markBackedUp(backup.madeAt);
    return saved;
  }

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
