import '../../models/app_error.dart';
import 'session_controller.dart';
import 'vault_session.dart';

/// One check of access before a sensitive action, such as showing a setup
/// key, bound to the session open when it began. A lock meanwhile makes
/// every step throw [AppError.sessionChanged].
class AccessCheck {
  AccessCheck._(this._session, this._open);

  /// A check of the open session, or null while the app is locked.
  static AccessCheck? of(SessionController session) {
    final open = session.current;
    return open == null ? null : AccessCheck._(session, open);
  }

  final SessionController _session;
  final VaultSession _open;

  /// Whether access holds without asking: within the grace period of the
  /// last check, or after a biometric check while biometric unlock is on.
  Future<bool> quick() async {
    _session.ensure(_open);
    return _session.verifyAccess();
  }

  /// Checks [passphrase]. Throws [AppError.wrongCredential] or
  /// [AppError.tooManyTries].
  Future<void> passphrase(String passphrase) async {
    _session.ensure(_open);
    await _session.confirmPassphrase(passphrase);
  }

  /// Checks biometrics. Throws [AppError.biometricNotPassed] when the
  /// check fails or is cancelled.
  Future<void> biometrics() async {
    _session.ensure(_open);
    if (!await _session.verifyAccess()) throw AppError.biometricNotPassed;
  }
}
