import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hashlib/codecs.dart';
import 'package:local_auth/local_auth.dart';

import '../../../shared/errors.dart';

/// Caches a vault's derived key in the OS keystore or keychain so the vault
/// can be unlocked with biometrics. The OS releases the key only after a
/// biometric check. The passphrase itself is never stored. Whether a vault
/// uses this is kept in its catalog record.
class SecureKeyStore {
  const SecureKeyStore();

  static const _keyPrefix = 'bitanon_vault_key_';

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      storageNamespace: 'bitanon_vault_keys',
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      // New fingerprints invalidate the Keystore key for good. Resetting
      // drops the cached keys, so reads return null and each vault turns
      // biometric unlock off, instead of failing on every try. Only cached
      // keys live in this namespace; passphrases still open every vault.
      resetOnError: true,
      migrateOnAlgorithmChange: false,
      biometricPromptTitle: 'Bitanon vault key',
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.passcode,
      accessControlFlags: [AccessControlFlag.biometryCurrentSet],
    ),
    mOptions: MacOsOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
      accessControlFlags: [AccessControlFlag.biometryCurrentSet],
    ),
  );

  static const _device = MethodChannel('dev.bitanon.authenticator/device');

  /// Android 9 and later, the first with a biometric prompt: before it, the
  /// secure storage saves the key without any check.
  static const _firstAndroidSdk = 28;
  static var _androidChecks = false;

  /// Reads the Android version once at startup. Until then, and when it
  /// can't be read, biometric unlock stays off on Android.
  static Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final sdk = await _device.invokeMethod<int>('sdkInt');
      _androidChecks = sdk != null && sdk >= _firstAndroidSdk;
    } on PlatformException {
      _androidChecks = false;
    } on MissingPluginException {
      _androidChecks = false;
    }
  }

  // Other platforms unlock with the passphrase only and need no OS keyring.
  static bool get supportsBiometricCache =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android => _androidChecks,
        TargetPlatform.iOS || TargetPlatform.macOS => true,
        _ => false,
      };

  /// Android's Keystore asks for biometrics while saving a key, as well as
  /// when reading it. The Keychain asks only when reading.
  static bool get _savingAsks =>
      defaultTargetPlatform == TargetPlatform.android;

  String _key(String id) => '$_keyPrefix$id';

  /// Saves [key] for vault [id] after exactly one biometric check, which
  /// proves biometric unlock works before it is turned on. Throws
  /// [AppError.biometricCheckFailed] when the check fails or is cancelled.
  Future<void> enroll(String id, Uint8List key) async {
    if (!_savingAsks &&
        !await Biometric.instance.authenticate(
          reason: 'Turn on biometric unlock',
        )) {
      throw AppError.biometricCheckFailed;
    }
    try {
      await saveKey(id, key);
    } catch (_) {
      throw AppError.biometricCheckFailed;
    }
  }

  /// Saves [key] for vault [id]. On Android this asks for biometrics.
  Future<void> saveKey(String id, Uint8List key) async {
    if (!supportsBiometricCache) {
      throw UnsupportedError('Biometric key storage is unavailable');
    }
    try {
      await _storage.write(key: _key(id), value: toBase64(key));
    } catch (_) {
      await clear(id);
      rethrow;
    }
  }

  /// The key cached for vault [id], released after a biometric check. Null
  /// when there is none, such as after the device's biometrics changed.
  /// Throws when the check fails or is cancelled.
  Future<Uint8List?> readKey(String id) async {
    if (!supportsBiometricCache) return null;
    final value = await _storage.read(key: _key(id));
    return value == null ? null : tryFromBase64(value);
  }

  Future<void> clear(String id) async {
    if (!supportsBiometricCache) return;
    await _storage.delete(key: _key(id));
  }
}

/// Thin wrapper over local_auth for biometric (Face ID or fingerprint)
/// unlock.
class Biometric {
  Biometric._();
  static final Biometric instance = Biometric._();

  final LocalAuthentication _auth = LocalAuthentication();

  /// True if the device has biometrics available.
  Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      return supported && canCheck;
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Prompts for biometric auth. Returns true on success.
  Future<bool> authenticate({String reason = 'Unlock your vault'}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
