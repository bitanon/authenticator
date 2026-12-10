import 'package:material_ui/material_ui.dart' show immutable;

import 'vault_record.dart';

/// The wrong passphrases entered in a row, and when the next may be
/// checked.
typedef WrongTries = ({int count, DateTime until});

/// What the app needs while it is locked: whether biometric unlock is on,
/// and the wait after wrong passphrases. It is stored unencrypted, beside
/// the encrypted vaults, so restarting the app doesn't end the wait.
@immutable
class LockState {
  const LockState({this.biometric = false, this.wrongTries});

  static const initial = LockState();

  /// Whether a key for biometric unlock is cached on this device.
  final bool biometric;
  final WrongTries? wrongTries;

  LockState withBiometric(bool on) =>
      LockState(biometric: on, wrongTries: wrongTries);

  /// This state with [tries], or with none after a right passphrase.
  LockState withWrongTries(WrongTries? tries) =>
      LockState(biometric: biometric, wrongTries: tries);

  Map<String, Object?> toJson() => {
    'biometric': biometric,
    'wrongTries': wrongTries?.count,
    'waitUntil': wrongTries?.until.millisecondsSinceEpoch,
  };

  /// Reads a stored state. Anything missing or invalid is off, or no wait.
  static LockState fromJson(Object? json) {
    if (json is! Map<String, Object?>) return initial;
    return LockState(
      biometric: json['biometric'] == true,
      wrongTries: switch ((json['wrongTries'], storedTime(json['waitUntil']))) {
        (final int count, final DateTime until) when count > 0 => (
          count: count,
          until: until,
        ),
        _ => null,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LockState &&
      other.biometric == biometric &&
      other.wrongTries == wrongTries;

  @override
  int get hashCode => Object.hash(biometric, wrongTries);
}
