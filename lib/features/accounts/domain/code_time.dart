import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show visibleForTesting;

/// The time codes are made for: the device clock, corrected by network time
/// when the device clock is off. Codes read it through [now], never the
/// device clock directly.
abstract final class CodeTime {
  static Duration _offset = Duration.zero;
  static DateTime? _measuredAt;

  /// A smaller difference is measuring noise, so the device clock stands.
  static const tolerance = Duration(milliseconds: 500);

  /// Network time minus the device clock, as last measured.
  static Duration get offset => _offset;

  /// When network time was last measured, by the device clock, or null
  /// before the first measurement.
  static DateTime? get measuredAt => _measuredAt;

  static DateTime now() => DateTime.now().add(_offset);

  /// Adopts [measured], network time minus the device clock, measured [at].
  static void adopt(Duration measured, DateTime at) {
    _offset = measured.abs() < tolerance ? Duration.zero : measured;
    _measuredAt = at;
  }

  /// Back to the device clock, as before any measurement.
  @visibleForTesting
  static void reset() {
    _offset = Duration.zero;
    _measuredAt = null;
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

final _httpDate = RegExp(
  r'^[A-Z][a-z]{2}, (\d{2}) ([A-Z][a-z]{2}) (\d{4}) (\d{2}):(\d{2}):(\d{2}) GMT$',
);

/// Network time minus the device clock, from the `Date` and `Age` headers of
/// a response to a request sent at [sent] by the device clock, answered
/// after [roundTrip] as a stopwatch measured it. Null when [date] isn't an
/// HTTP date.
///
/// `Date` drops the fraction of a second, so half a second is added back.
/// `Age` is how long a cache held the response. The server's moment is
/// taken as the middle of the round trip.
Duration? offsetFromHttpDate(
  String? date, {
  String? age,
  required DateTime sent,
  required Duration roundTrip,
}) {
  final match = _httpDate.firstMatch(date?.trim() ?? '');
  final month = _months.indexOf(match?.group(2) ?? '') + 1;
  if (match == null || month == 0) return null;
  int field(int group) => int.parse(match.group(group)!);
  final server = DateTime.utc(
    field(3),
    month,
    field(1),
    field(4),
    field(5),
    field(6),
    500,
  ).add(Duration(seconds: math.max(0, int.tryParse(age?.trim() ?? '') ?? 0)));
  return server.difference(sent.add(roundTrip ~/ 2));
}
