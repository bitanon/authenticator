import 'dart:convert';

import '../../../shared/errors.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/lock_state.dart';
import 'vault_codec.dart';
import 'vault_crypto.dart';

export 'vault_repository_native.dart'
    if (dart.library.js_interop) 'vault_repository_web.dart';

/// One complete, numbered snapshot of what the app stores: the settings and
/// the lock state, which work while the app is locked, and every vault,
/// sealed in one envelope. Storage replaces the whole snapshot at once and
/// only accepts the direct successor of the stored one.
class VaultRevision {
  const VaultRevision(
    this.number, {
    this.settings = const AppSettings(),
    this.lock = LockState.initial,
    this.data,
  });

  static const version = 1;
  static const empty = VaultRevision(0);

  final int number;
  final AppSettings settings;
  final LockState lock;

  /// Every vault, sealed under the passphrase, or null until one is set.
  final String? data;

  /// The revision after this one, with the given parts replaced.
  VaultRevision next({AppSettings? settings, LockState? lock, String? data}) =>
      VaultRevision(
        number + 1,
        settings: settings ?? this.settings,
        lock: lock ?? this.lock,
        data: data ?? this.data,
      );

  String encode() => jsonEncode({
    'version': version,
    'revision': number,
    'settings': settings.toJson(),
    'lock': lock.toJson(),
    'data': data,
  });

  /// Throws [AppError.unsupportedFile] unless the stored vaults, when there
  /// are any, are an envelope of the app's own kind.
  static VaultRevision decode(String text) {
    if (VaultCodec.parseJson(text)
        case {
          'version': VaultRevision.version,
          'revision': final int number,
          'settings': final Object? settings,
          'lock': final Object? lock,
          'data': final String? data,
        }
        when number >= 0) {
      if (data != null && VaultCrypto.envelopeId(data) != VaultCrypto.dataId) {
        throw AppError.unsupportedFile;
      }
      return VaultRevision(
        number,
        settings: AppSettings.fromJson(settings),
        lock: LockState.fromJson(lock),
        data: data,
      );
    }
    throw AppError.unsupportedFile;
  }
}
