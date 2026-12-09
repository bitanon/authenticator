import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hashlib/codecs.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Caches a vault's derived key in the OS keystore or keychain so the vault
/// can be unlocked with biometrics. The OS releases the key only after a
/// biometric check. The passphrase itself is never stored.
class SecureKeyStore {
  SecureKeyStore._();
  static final SecureKeyStore instance = SecureKeyStore._();

  static const _keyPrefix = 'bitanon_protected_vault_key_';
  static const _flagPrefix = 'bitanon_protected_biometric_';

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      storageNamespace: 'bitanon_protected_vaults',
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      resetOnError: false,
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

  // Other platforms unlock with the passphrase only and need no OS keyring.
  static bool get supportsBiometricCache =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS => true,
        _ => false,
      };

  String _key(String id) => '$_keyPrefix$id';
  String _flag(String id) => '$_flagPrefix$id';

  Future<void> saveKey(String id, Uint8List key) async {
    if (!supportsBiometricCache) {
      throw UnsupportedError('Biometric key storage is unavailable');
    }
    final prefs = await SharedPreferences.getInstance();
    try {
      await _storage.write(key: _key(id), value: toBase64(key));
      if (!await prefs.setBool(_flag(id), true)) {
        throw StateError('Could not save biometric preference');
      }
    } catch (_) {
      await clear(id);
      rethrow;
    }
  }

  Future<Uint8List?> readKey(String id) async {
    if (!supportsBiometricCache) return null;
    final v = await _storage.read(key: _key(id));
    if (v == null) return null;
    try {
      return fromBase64(v);
    } catch (_) {
      return null;
    }
  }

  /// Reads enrollment metadata without accessing the authentication-gated key.
  Future<bool> isEnabled(String id) async {
    if (!supportsBiometricCache) return false;
    return (await SharedPreferences.getInstance()).getBool(_flag(id)) ?? false;
  }

  Future<void> clear(String id) async {
    if (!supportsBiometricCache) return;
    await _storage.delete(key: _key(id));
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_flag(id))) {
      throw StateError('Could not clear biometric preference');
    }
  }
}

/// Thin wrapper over local_auth for biometric (Face ID / fingerprint) unlock.
class Biometric {
  Biometric._();
  static final Biometric instance = Biometric._();

  final LocalAuthentication _auth = LocalAuthentication();

  /// True if the device has biometrics (or device credentials) available.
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
