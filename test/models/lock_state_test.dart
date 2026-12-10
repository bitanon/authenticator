import 'package:authenticator/models/lock_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t2 = DateTime(2026, 1, 2);

  test('round-trips', () {
    final state = const LockState(
      biometric: true,
    ).withWrongTries((count: 3, until: t2));
    expect(LockState.fromJson(state.toJson()), state);
    expect(LockState.fromJson(LockState.initial.toJson()), LockState.initial);
  });

  test('reads anything odd as off and no wait', () {
    for (final odd in [
      null,
      'locked',
      {'biometric': 'yes', 'wrongTries': 3},
      {'wrongTries': 0, 'waitUntil': t2.millisecondsSinceEpoch},
      {'wrongTries': 'two', 'waitUntil': t2.millisecondsSinceEpoch},
    ]) {
      expect(LockState.fromJson(odd), LockState.initial, reason: '$odd');
    }
  });
}
