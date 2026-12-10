// Runs the checks CI runs, in order, and stops at the first that fails.
//
// Run it from the project root: dart run tool/verify.dart
// Add --fix to format the code instead of only checking it.
import 'dart:io';

Future<void> main(List<String> args) async {
  final fix = args.contains('--fix');
  final steps = [
    ['flutter', 'pub', 'get'],
    [
      'dart',
      'format',
      if (!fix) ...['--output=none', '--set-exit-if-changed'],
      'lib',
      'test',
      'tool',
    ],
    ['flutter', 'analyze', '--no-pub'],
    ['dart', 'run', 'tool/check_consistency.dart'],
    ['flutter', 'test', '--no-pub'],
  ];
  for (final step in steps) {
    final command = step.join(' ');
    stdout.writeln('\n> $command');
    final process = await Process.start(
      step.first,
      step.sublist(1),
      mode: ProcessStartMode.inheritStdio,
      runInShell: Platform.isWindows,
    );
    final code = await process.exitCode;
    if (code != 0) {
      stderr.writeln('\nFailed: $command');
      exitCode = code;
      return;
    }
  }
  stdout.writeln('\nAll checks passed.');
}
