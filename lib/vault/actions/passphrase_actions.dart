import 'dart:typed_data';

import '../../models/app_error.dart';
import '../../models/lock_state.dart';
import '../../models/vault_data.dart';
import '../../models/vault_record.dart';
import '../rules/passphrase_rules.dart';
import '../rules/vault_rules.dart';
import '../session/biometric_key.dart';
import '../session/session_controller.dart';
import '../session/vault_session.dart';

/// The app's one passphrase: setting it on first run, changing it, and
/// biometric unlock, which caches the key it makes.
class PassphraseActions {
  PassphraseActions(this.session, this.now, this.newId);

  final SessionController session;
  final DateTime Function() now;
  final String Function() newId;

  BiometricKey get _biometric => session.biometric;

  /// Sets the passphrase on first run, with one vault called
  /// [defaultVaultName], and unlocks the app. With [biometric], the key is
  /// cached for biometric unlock first, after one biometric check. Throws
  /// [AppError.biometricSetupFailed] when that check fails or is cancelled,
  /// and sets nothing.
  Future<void> setUp(String passphrase, {bool biometric = false}) =>
      session.begin(() async {
        if (!meetsPassphraseRule(passphrase)) {
          throw const AppError.invalidInput(passphraseRule);
        }
        final record = VaultRecord(
          id: newId(),
          name: defaultVaultName,
          createdAt: now(),
        );
        final created = await VaultSession.create(
          passphrase,
          data: VaultData(vaults: [Vault(record, emptyContents)]),
        );
        if (biometric) {
          try {
            await _biometric.enroll(created.key);
          } on AppError {
            created.wipe();
            throw AppError.biometricSetupFailed;
          }
        }
        return (created, LockState(biometric: biometric));
      });

  /// Turns on biometric unlock after one biometric check. Throws
  /// [AppError.biometricCheckFailed] when it doesn't pass.
  Future<void> enableBiometric() => session.withSession(
    // A lock during the prompt wipes the session key, so cache a copy.
    (open) => withKeyCopy(open.key, _biometric.turnOn),
  );

  /// Turns off biometric unlock once [passphrase] is checked, and removes
  /// the cached key, in one save. Throws what
  /// [VaultCredentials.confirm] throws.
  Future<void> disableBiometric(String passphrase) =>
      session.withSession((open) async {
        await session.credentials.confirm(passphrase, open, endWait: false);
        await _biometric.forget(endWait: true);
      });

  /// Throws [AppError.biometricUnavailable] unless this device can keep the
  /// key behind a biometric check.
  Future<void> requireBiometric() async {
    if (!await _biometric.keys.biometricAvailable()) {
      throw AppError.biometricUnavailable;
    }
  }

  /// Offers biometric unlock, once [requestConsent] agrees.
  Future<void> enrollBiometric(Future<bool> Function() requestConsent) async {
    final open = session.current;
    if (open == null || _biometric.enabled) return;
    if (!await requestConsent()) return;
    if (identical(open, session.current)) await enableBiometric();
  }

  /// Seals every vault again under [next], with a fresh salt, once
  /// [current] is checked. No biometric check stands in for [current].
  /// [biometric] turns biometric unlock on or off, or when null keeps it.
  /// The vaults count as changed, so the backup reminder shows: older
  /// backups open only with [current]. Returns whether biometric unlock is
  /// on afterwards: off when turning it on was cancelled.
  Future<bool> changePassphrase({
    required String current,
    required String next,
    bool? biometric,
  }) => session.withSession((old) async {
    if (!meetsPassphraseRule(next)) {
      throw const AppError.invalidInput(passphraseRule);
    }
    if (next == current) throw const AppError.invalidInput(samePassphrase);
    await session.credentials.confirm(current, old, endWait: false);
    session.ensure(old);
    final had = _biometric.enabled;
    final want = biometric ?? had;
    final fresh = await VaultSession.create(next, data: old.data);
    await withKeyCopy(fresh.key, (key) async {
      // Turning it on asks for the check first, so one save holds the new
      // passphrase and the setting. Cancelled, the passphrase still
      // changes, with biometric unlock off.
      final enrolled = want && !had && await _tryEnroll(key);
      try {
        await session.rekey(old, fresh, biometric: had ? want : enrolled);
      } catch (_) {
        if (enrolled) await _biometric.forget();
        rethrow;
      }
      if (had && want) await _biometric.replace(key);
      if (had && !want) await _biometric.forget();
    });
    return _biometric.enabled;
  });

  Future<bool> _tryEnroll(Uint8List key) async {
    try {
      await _biometric.enroll(key);
      return true;
    } catch (_) {
      return false;
    }
  }
}
