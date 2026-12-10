// Checks the project rules the analyzer can't: shared icons, colors, timings
// and spacing, file length, plain text with no dashes or hidden characters,
// and an app version in step with pubspec.yaml.
//
// Run it from the project root: dart run tool/check_consistency.dart
import 'dart:convert';
import 'dart:io';

/// The longest a Dart file may be.
const maxLines = 300;

/// Characters no text file may hold, by code point.
const banned = {
  0x2013: 'an en dash. Use "to" or a comma',
  0x2014: 'an em dash. Use a comma, a colon, parentheses or a full stop',
  0x200B: 'a zero-width space',
  0x200C: 'a zero-width non-joiner',
  0x200D: 'a zero-width joiner',
  0x2060: 'a word joiner',
  0xFEFF: 'a byte order mark',
  0x00A0: 'a non-breaking space. Use a plain space',
};

/// File types that are never read as text.
const binaryTypes = {
  'png', 'jpg', 'jpeg', 'gif', 'webp', 'ico', 'icns', 'ttf', 'otf', //
  'woff', 'woff2', 'jar', 'wasm', 'zip', 'jks', 'keystore',
};

/// Shared UI code outside the presentation folders.
const sharedUi = {
  'lib/shared/overlays.dart',
  'lib/shared/command_palette.dart',
  'lib/shared/forms.dart',
};

final _icons = RegExp(r'\bIcons\.');
final _colors = RegExp(r'\bColor\(0x');
final _durations = RegExp(r'\bDuration\(\s*(milliseconds|seconds)\b');
final _spacing = RegExp(
  r'\b(EdgeInsets(Directional)?\.\w+|BorderRadius\.circular)\(',
);

/// A number on its own, not part of a name or a multiple of a token.
final _number = RegExp(r'(?<![\w.]|[*/]\s*)\d+(\.\d+)?(?![\w.])');
final _comment = RegExp(r'//[^\n]*');

final problems = <String>[];

void main() {
  for (final path in _files()) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    if (bytes.contains(0)) continue;
    final text = utf8.decode(bytes, allowMalformed: true);
    _checkText(path, text);
    if (path.endsWith('.dart')) _checkDart(path, text);
  }
  _checkVersion();
  for (final problem in problems) {
    stdout.writeln(problem);
  }
  if (problems.isEmpty) {
    stdout.writeln('No problems found.');
  } else {
    stdout.writeln('${problems.length} problems found.');
    exitCode = 1;
  }
}

/// The version About shows must be the one pubspec.yaml builds.
void _checkVersion() {
  final pubspec = RegExp(
    r'^version:\s*([^+\s]+)',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync())?.group(1);
  const settings = 'lib/features/settings/domain/app_settings.dart';
  final app = RegExp(
    r"appVersion = '([^']+)'",
  ).firstMatch(File(settings).readAsStringSync())?.group(1);
  if (pubspec == null || pubspec != app) {
    problems.add(
      '$settings: appVersion is $app but pubspec.yaml builds $pubspec. '
      'Run dart run tool/bump_version.dart to change both.',
    );
  }
}

/// The project's files, tracked or new but not ignored, and the skills.
List<String> _files() {
  final git = Process.runSync('git', [
    'ls-files',
    '--cached',
    '--others',
    '--exclude-standard',
  ]);
  if (git.exitCode != 0) {
    stderr.writeln('git ls-files failed: ${git.stderr}');
    exit(2);
  }
  final paths = {
    for (final line in LineSplitter.split(git.stdout as String))
      if (line.isNotEmpty) line,
  };
  final skills = Directory('.claude/skills');
  if (skills.existsSync()) {
    for (final entity in skills.listSync(recursive: true)) {
      if (entity is File) paths.add(entity.path.replaceAll(r'\', '/'));
    }
  }
  return [
    for (final path in paths.toList()..sort())
      if (!binaryTypes.contains(path.split('.').last.toLowerCase())) path,
  ];
}

void _report(String path, int line, String message) =>
    problems.add('$path:$line: $message');

void _checkText(String path, String text) {
  final lines = LineSplitter.split(text).toList();
  for (final (i, line) in lines.indexed) {
    for (final rune in line.runes) {
      final reason = banned[rune];
      if (reason != null) _report(path, i + 1, 'Holds $reason.');
    }
  }
}

void _checkDart(String path, String text) {
  final lines = LineSplitter.split(text).toList();
  final dartRoot = ['lib/', 'test/', 'tool/'].any(path.startsWith);
  if (dartRoot && lines.length > maxLines) {
    _report(
      path,
      lines.length,
      'Has ${lines.length} lines, more than $maxLines. Split off a '
      'self-contained part into its own file next to it.',
    );
  }
  if (!path.startsWith('lib/')) return;
  // Blank out comments, keeping offsets, so they don't count.
  final code = text.replaceAllMapped(
    _comment,
    (m) => ' ' * m[0]!.length,
  );
  final theme = path.startsWith('lib/shared/theme/');
  final ui =
      path.contains('/presentation/') ||
      path.startsWith('lib/app/shell/') ||
      path.startsWith('lib/shared/widgets/') ||
      sharedUi.contains(path);
  void find(RegExp pattern, String message) {
    for (final match in pattern.allMatches(code)) {
      _report(path, _lineOf(code, match.start), message);
    }
  }

  if (path != 'lib/shared/app_icons.dart') {
    find(
      _icons,
      'Uses Icons directly. Use AppIcon from shared/app_icons.dart.',
    );
  }
  if (!theme) {
    find(_colors, 'Uses a raw color. Use a color from context.theme.');
  }
  if (ui) {
    find(_durations, 'Uses a raw duration. Use Motion from theme/tokens.dart.');
  }
  if (!theme && path != 'lib/shared/layout.dart') {
    for (final match in _spacing.allMatches(code)) {
      final args = _arguments(code, match.end);
      final raw = _number.allMatches(args).where((n) => num.parse(n[0]!) != 0);
      if (raw.isNotEmpty) {
        _report(
          path,
          _lineOf(code, match.start),
          'Uses a raw size in ${match[1]}. Use Space or Radii from '
          'theme/tokens.dart.',
        );
      }
    }
  }
}

/// The text between the bracket that opens at [start] and its match.
String _arguments(String code, int start) {
  var depth = 1;
  for (var i = start; i < code.length; i++) {
    final char = code[i];
    if (char == '(') depth++;
    if (char == ')' && --depth == 0) return code.substring(start, i);
  }
  return code.substring(start);
}

int _lineOf(String text, int offset) =>
    '\n'.allMatches(text.substring(0, offset)).length + 1;
