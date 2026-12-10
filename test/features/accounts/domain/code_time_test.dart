import 'package:authenticator/features/accounts/domain/code_time.dart';
import 'package:authenticator/features/accounts/domain/otp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sent = DateTime.utc(2026, 12, 10, 9, 0, 0);
  const roundTrip = Duration(milliseconds: 200);

  tearDown(CodeTime.reset);

  group('offsetFromHttpDate', () {
    test('measures from the middle of the round trip', () {
      final offset = offsetFromHttpDate(
        'Thu, 10 Dec 2026 09:01:30 GMT',
        sent: sent,
        roundTrip: roundTrip,
      );
      // 09:01:30.5 on the server against 09:00:00.1 on the device.
      expect(offset, const Duration(seconds: 90, milliseconds: 400));
    });

    test('adds the time a cache held the response', () {
      final offset = offsetFromHttpDate(
        'Thu, 10 Dec 2026 08:59:00 GMT',
        age: '60',
        sent: sent,
        roundTrip: roundTrip,
      );
      expect(offset, const Duration(milliseconds: 400));
    });

    test('reads a clock that is behind as a negative offset', () {
      final offset = offsetFromHttpDate(
        'Thu, 10 Dec 2026 08:59:00 GMT',
        sent: sent,
        roundTrip: roundTrip,
      );
      // 08:59:00.5 on the server against 09:00:00.1 on the device.
      expect(offset, const Duration(milliseconds: -59600));
    });

    test('ignores what is not an HTTP date', () {
      for (final date in [
        null,
        '',
        'yesterday',
        'Thu, 10 Foo 2026 09:00:00 GMT',
      ]) {
        expect(
          offsetFromHttpDate(date, sent: sent, roundTrip: roundTrip),
          isNull,
        );
      }
    });

    test('ignores a negative or unreadable age', () {
      for (final age in ['-30', 'soon']) {
        expect(
          offsetFromHttpDate(
            'Thu, 10 Dec 2026 09:00:00 GMT',
            age: age,
            sent: sent,
            roundTrip: roundTrip,
          ),
          const Duration(milliseconds: 400),
        );
      }
    });
  });

  group('CodeTime', () {
    test('keeps the device clock for a difference within tolerance', () {
      CodeTime.adopt(const Duration(milliseconds: 400), DateTime(2026));
      expect(CodeTime.offset, Duration.zero);
      CodeTime.adopt(-const Duration(milliseconds: 499), DateTime(2026));
      expect(CodeTime.offset, Duration.zero);
      CodeTime.adopt(const Duration(milliseconds: 500), DateTime(2026));
      expect(CodeTime.offset, const Duration(milliseconds: 500));
    });

    test('codes follow the corrected time', () {
      const period = 30;
      final before = Otp.step(period);
      CodeTime.adopt(const Duration(minutes: 5), DateTime(2026));
      expect(Otp.step(period), inInclusiveRange(before + 10, before + 11));
      CodeTime.adopt(Duration.zero, DateTime(2026));
      expect(Otp.step(period), inInclusiveRange(before, before + 1));
    });
  });

  group('CodeTime when the device clock jumps', () {
    var wall = sent;
    var elapsed = Duration.zero;

    setUp(() {
      wall = sent;
      elapsed = Duration.zero;
      CodeTime.useClocks(wall: () => wall, elapsed: () => elapsed);
    });

    void pass(Duration time, {Duration jump = Duration.zero}) {
      wall = wall.add(time + jump);
      elapsed += time;
    }

    test('follows the system setting the clock right', () {
      CodeTime.adopt(const Duration(hours: 1), wall);
      pass(const Duration(seconds: 10), jump: const Duration(hours: 1));
      expect(CodeTime.now(), sent.add(const Duration(hours: 1, seconds: 10)));
      expect(CodeTime.offset, Duration.zero);
    });

    test('keeps the time when the clock is set back', () {
      CodeTime.adopt(Duration.zero, wall);
      pass(const Duration(seconds: 5), jump: -const Duration(hours: 1));
      expect(CodeTime.now(), sent.add(const Duration(seconds: 5)));
      expect(CodeTime.offset, const Duration(hours: 1));
    });

    test('keeps the offset across sleep', () {
      CodeTime.adopt(const Duration(minutes: 3), wall);
      pass(Duration.zero, jump: const Duration(hours: 2));
      expect(CodeTime.offset, const Duration(minutes: 3));
      expect(CodeTime.now(), sent.add(const Duration(hours: 2, minutes: 3)));
    });

    test('trusts the device clock before any measurement', () {
      CodeTime.now();
      pass(const Duration(seconds: 1), jump: -const Duration(hours: 1));
      expect(CodeTime.offset, Duration.zero);
    });

    test('ignores a small drift', () {
      CodeTime.adopt(const Duration(minutes: 3), wall);
      pass(
        const Duration(minutes: 1),
        jump: -const Duration(milliseconds: 300),
      );
      expect(CodeTime.now(), isNotNull);
      expect(CodeTime.offset, const Duration(minutes: 3));
    });
  });
}
