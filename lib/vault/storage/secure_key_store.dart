import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hashlib/codecs.dart';

import '../../models/app_error.dart';
import '../../services/biometric.dart';

/// Caches the app's derived key in the OS keystore or keychain so the app
/// can be unlocked with biometrics. The OS releases the key only after a
/// biometric check. The passphrase itself is never stored. Whether the app
/// uses this is kept in its lock state.
class SecureKeyStore {
  const SecureKeyStore();

  static const _keyName = 'bitanon_app_key';

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      storageNamespace: 'bitanon_keys',
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      // New fingerprints invalidate the Keystore key for good. Resetting
      // drops the cached key, so reads return null and the app turns
      // biometric unlock off, instead of failing on every try. Only the
      // cached key lives in this namespace; the passphrase still works.
      resetOnError: true,
      migrateOnAlgorithmChange: false,
      biometricPromptTitle: 'Unlock Bitanon',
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

  /// Whether this platform can keep the key behind a biometric check.
  bool get supportsBiometric => _supported;

  /// Whether the key can be kept behind a biometric check now: the platform
  /// supports it and the device has biometrics set up.
  Future<bool> biometricAvailable() async =>
      _supported && await Biometric.instance.isAvailable();

  /// False in a macOS build signed without a team, which the keychain
  /// refuses: `--dart-define=MACOS_KEYCHAIN=false`.
  static const _macKeychain = bool.fromEnvironment(
    'MACOS_KEYCHAIN',
    defaultValue: true,
  );

  // Other platforms unlock with the passphrase only and need no OS keyring.
  static bool get _supported =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android => _androidChecks,
        TargetPlatform.iOS => true,
        TargetPlatform.macOS => _macKeychain,
        _ => false,
      };

  /// Android's Keystore asks for biometrics while saving a key, as well as
  /// when reading it. The Keychain asks only when reading.
  static bool get _savingAsks =>
      defaultTargetPlatform == TargetPlatform.android;

  /// Saves [key] after exactly one biometric check, which proves biometric
  /// unlock works before it is turned on. Throws
  /// [AppError.biometricCheckFailed] when the check fails or is cancelled.
  Future<void> enroll(Uint8List key) async {
    if (!_savingAsks &&
        !await Biometric.instance.authenticate(
          reason: 'Turn on biometric unlock',
        )) {
      throw AppError.biometricCheckFailed;
    }
    try {
      await saveKey(key);
    } catch (_) {
      throw AppError.biometricCheckFailed;
    }
  }

  /// Saves [key]. On Android this asks for biometrics.
  Future<void> saveKey(Uint8List key) async {
    if (!_supported) {
      throw UnsupportedError('Biometric key storage is unavailable');
    }
    try {
      await answerOrClose(
        () => _storage.write(key: _keyName, value: toBase64(key)),
      );
    } catch (_) {
      await clear();
      rethrow;
    }
  }

  /// The cached key, released after a biometric check. Null when there is
  /// none, such as after the device's biometrics changed. Throws when the
  /// check fails or is cancelled.
  Future<Uint8List?> readKey() async {
    if (!_supported) return null;
    final value = await answerOrClose(() => _storage.read(key: _keyName));
    return value == null ? null : tryFromBase64(value);
  }

  Future<void> clear() async {
    if (!_supported) return;
    await _storage.delete(key: _keyName);
  }
}

/// How long an answer may take to arrive after the biometric prompt closes.
const promptAnswerGrace = Duration(seconds: 2);

/// Runs [operation], which shows Android's biometric prompt, and fails it
/// with [PromptClosed] when the prompt closes and no answer follows within
/// [promptAnswerGrace]. The secure storage never answers when the prompt's
/// Cancel button is pressed, which would leave the app waiting for good.
/// The prompt covers the app, so its closing shows as the app resuming.
@visibleForTesting
Future<T> answerOrClose<T>(Future<T> Function() operation) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return operation();
  }
  final answer = Completer<T>();
  var covered = false;
  Timer? closed;
  final listener = AppLifecycleListener(
    onStateChange: (state) {
      closed?.cancel();
      if (state != AppLifecycleState.resumed) {
        covered = true;
      } else if (covered) {
        closed = Timer(promptAnswerGrace, () {
          if (!answer.isCompleted) answer.completeError(const PromptClosed());
        });
      }
    },
  );
  operation().then(
    (value) {
      if (!answer.isCompleted) answer.complete(value);
    },
    onError: (Object error, StackTrace stack) {
      if (!answer.isCompleted) answer.completeError(error, stack);
    },
  );
  return answer.future.whenComplete(() {
    closed?.cancel();
    listener.dispose();
  });
}

/// The biometric prompt closed without an answer, as when it was cancelled.
class PromptClosed implements Exception {
  const PromptClosed();
}
