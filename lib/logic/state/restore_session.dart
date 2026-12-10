import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../../vault/actions/restore_actions.dart';
import '../../vault/rules/restore_rules.dart';
import '../../vault/storage/backup_file.dart';
import 'app_controller.dart';

/// Asks for the passphrase a backup was saved under and hands it to
/// `onSubmit`, which throws while it is wrong. Completes once the prompt
/// closes.
typedef AskBackupPassphrase = Future<void> Function(
  Future<void> Function(String passphrase) onSubmit,
);

/// One restore from a backup file: the opened backup, what to do with each
/// of its vaults, and the auto-lock hold its keys need. The restore screen
/// creates it and disposes it, which wipes the backup's key.
class RestoreSession extends ChangeNotifier {
  RestoreSession(this._app, {Future<String?> Function()? pick})
    : _pick = pick ?? BackupFile.pick;

  final AppController _app;
  final Future<String?> Function() _pick;
  OpenedBackup? _backup;
  final _choices = <String, RestoreChoice>{};

  /// The accounts unticked in each vault, kept across its modes.
  final _unticked = <String, Set<String>>{};
  var _disposed = false;

  /// Lets go of the auto-lock hold that the opened backup's keys keep.
  void Function()? _release;

  /// The opened backup, or null until one opens.
  OpenedBackup? get backup => _backup;

  /// Picks a backup file and opens it: with the app's key when it was saved
  /// under the current passphrase, otherwise with the passphrase [ask]
  /// collects. Nothing changes when no file is picked or it doesn't open.
  Future<void> open(AskBackupPassphrase ask) async {
    final file = await _app.session.autoLock.whileAway(_pick);
    if (file == null || _disposed) return;
    var opened = _app.restores.openWithAppKey(file);
    if (opened == null) {
      // A backup that opens after the prompt closed, such as on a lock, has
      // no one to keep its key, so it is wiped here.
      var waiting = true;
      try {
        await ask((passphrase) async {
          final result = await _app.restores.openWithPassphrase(
            file,
            passphrase,
          );
          if (!waiting || _disposed) return result.dispose();
          opened?.dispose();
          opened = result;
        });
      } finally {
        waiting = false;
      }
    }
    final backup = opened;
    if (backup == null) return;
    if (_disposed) return backup.dispose();
    // The key and accounts it holds lock with the app.
    _release ??= _app.session.autoLock.hold();
    _backup?.dispose();
    _backup = backup;
    _unticked.clear();
    _choices
      ..clear()
      ..addAll({
        for (final entry in backup.entries)
          entry.id: (mode: entry.modes.first, accountIds: null),
      });
    notifyListeners();
  }

  /// What to do with [entry].
  RestoreChoice choiceOf(RestoreEntry entry) => _choices[entry.id]!;

  /// Sets what to do with [entry]. Accounts that were unticked stay
  /// unticked in every mode that can tick them.
  void chooseMode(RestoreEntry entry, RestoreMode mode) =>
      _set(entry, mode, _pickable(entry, mode).difference(_untickedIn(entry)));

  /// Picks which of [entry]'s accounts to restore. A pick of every account
  /// that can be picked counts as all of them, so Add and Add as copy bring
  /// the archived accounts too.
  void pick(RestoreEntry entry, Set<String> ids) {
    final mode = choiceOf(entry).mode;
    final pickable = _pickable(entry, mode);
    // Accounts this mode can't tick keep their mark for the next mode.
    _unticked[entry.id] = {
      ..._untickedIn(entry).difference(pickable),
      ...pickable.difference(ids),
    };
    _set(entry, mode, ids);
  }

  Set<String> _untickedIn(RestoreEntry entry) =>
      _unticked[entry.id] ?? const <String>{};

  void _set(RestoreEntry entry, RestoreMode mode, Set<String>? ids) {
    final all = ids != null && ids.containsAll(_pickable(entry, mode));
    _choices[entry.id] = (mode: mode, accountIds: all ? null : ids);
    notifyListeners();
  }

  /// For a merge, which of [entry]'s accounts this device's vault holds
  /// already and which it deleted. Null for any other mode.
  MergeStatus? mergeStatusOf(RestoreEntry entry) =>
      _statusFor(entry, choiceOf(entry).mode);

  MergeStatus? _statusFor(RestoreEntry entry, RestoreMode mode) =>
      mode == RestoreMode.merge
      ? entry.statusIn(_app.contentsOf(entry.id))
      : null;

  /// The IDs of [entry]'s accounts that [mode] can bring: all but those
  /// this device deleted, when merging.
  Set<String> _pickable(RestoreEntry entry, RestoreMode mode) {
    final deleted = _statusFor(entry, mode)?.deleted ?? const <String>{};
    return {
      for (final account in entry.accounts)
        if (!deleted.contains(account.id)) account.id,
    };
  }

  /// Whether [entry]'s account [id] can be picked: not one this device
  /// deleted, when merging.
  bool canPick(RestoreEntry entry, String id) =>
      !(mergeStatusOf(entry)?.deleted.contains(id) ?? false);

  /// The IDs of [entry]'s accounts to restore: the ones picked, or every
  /// account that can be picked.
  Set<String> picksOf(RestoreEntry entry) =>
      choiceOf(entry).accountIds ?? _pickable(entry, choiceOf(entry).mode);

  /// Whether any vault is chosen for restoring.
  bool get hasWork => (_backup?.entries ?? const <RestoreEntry>[]).any(
    (entry) => choiceOf(entry).mode != RestoreMode.skip,
  );

  /// Restores the chosen vaults and accounts as one revision.
  Future<RestoreResult> restore() async {
    final backup = _backup;
    if (backup == null) throw StateError('No backup is open');
    return _app.restores.applyRestore(backup, Map.of(_choices));
  }

  @override
  void dispose() {
    _disposed = true;
    _backup?.dispose();
    _release?.call();
    super.dispose();
  }
}
