import 'package:material_ui/material_ui.dart';

/// A count followed by its noun: "1 account", "3 accounts".
String countLabel(int count, String noun) =>
    '$count $noun${count == 1 ? '' : 's'}';

/// A short countdown, such as "1:42" or "0:07". With [roundUp], a part of a
/// second counts as a whole one.
String countdown(Duration duration, {bool roundUp = false}) {
  final exact = duration.inMilliseconds / Duration.millisecondsPerSecond;
  final seconds = (roundUp ? exact.ceil() : exact.floor()).clamp(0, 359999);
  final rest = (seconds % 60).toString().padLeft(2, '0');
  return '${seconds ~/ 60}:$rest';
}

/// A duration read aloud, such as "1 minute 42 seconds".
String spokenDuration(Duration duration) {
  final seconds = duration.inSeconds.clamp(0, 359999);
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return [
    if (minutes > 0) countLabel(minutes, 'minute'),
    if (rest > 0 || minutes == 0) countLabel(rest, 'second'),
  ].join(' ');
}

/// A short choice of duration that fits a segment, such as "30 sec" or
/// "2 min".
String durationLabel(Duration duration) => duration.inSeconds % 60 == 0
    ? '${duration.inMinutes} min'
    : '${duration.inSeconds} sec';

/// A date in the device's format.
String shortDate(BuildContext context, DateTime time) =>
    MaterialLocalizations.of(context).formatMediumDate(time.toLocal());

/// How long ago [time] was: "just now", "5 minutes ago", "3 hours ago",
/// "2 days ago", or the date after a week.
String relativeTime(BuildContext context, DateTime time, DateTime now) {
  final since = now.difference(time);
  if (since.inMinutes < 1) return 'just now';
  if (since.inHours < 1) {
    return '${countLabel(since.inMinutes, 'minute')} ago';
  }
  if (since.inDays < 1) return '${countLabel(since.inHours, 'hour')} ago';
  if (since.inDays < 7) return '${countLabel(since.inDays, 'day')} ago';
  return shortDate(context, time);
}

/// A code read aloud one digit at a time.
String spokenCode(String code) => code.split('').join(' ');
