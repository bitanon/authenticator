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
}
