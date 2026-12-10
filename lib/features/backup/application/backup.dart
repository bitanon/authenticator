import '../../../shared/errors.dart';
import '../../vault/application/session_controller.dart';
import '../data/backup_bundle.dart';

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

  /// Records that a backup made at [time] was saved. Skipped when the app
  /// locked meanwhile, which only leaves the reminder showing.
  Future<void> markBackedUp(DateTime time) async {
    try {
      await session.withSession(
        (open) => session.save(open, open.data.copyWith(backedUpAt: time)),
      );
    } on AppError catch (error) {
      if (!identical(error, AppError.sessionChanged)) rethrow;
    }
  }

  /// Hides the backup reminder until something changes again.
  Future<void> dismissReminder() => session.withSession(
    (open) =>
        session.save(open, open.data.copyWith(reminderDismissedAt: now())),
  );
}
