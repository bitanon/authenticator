// Sets the app version in pubspec.yaml and appVersion together, and raises
// the build number by one, since the stores refuse a build number twice.
//
// Run it from the project root with one of:
//   dart run tool/bump_version.dart patch   1.2.3 to 1.2.4
//   dart run tool/bump_version.dart minor   1.2.3 to 1.3.0
//   dart run tool/bump_version.dart major   1.2.3 to 2.0.0
//   dart run tool/bump_version.dart build   the same version, next build
//   dart run tool/bump_version.dart 1.4.0
import 'dart:io';

const _settings = 'lib/features/settings/domain/app_settings.dart';
final _pubspecVersion = RegExp(
  r'^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$',
  multiLine: true,
);
final _appVersion = RegExp(r"appVersion = '[^']*'");
final _plain = RegExp(r'^\d+\.\d+\.\d+$');

void main(List<String> args) {
  if (args.length != 1) return _usage();
  final pubspec = File('pubspec.yaml');
  final settings = File(_settings);
  final pubspecText = pubspec.readAsStringSync();
  final match = _pubspecVersion.firstMatch(pubspecText);
  if (match == null) {
    stderr.writeln('pubspec.yaml has no version like 1.2.3+4.');
    exitCode = 1;
    return;
  }
  final [major, minor, patch, build] = [
    for (var group = 1; group <= 4; group++) int.parse(match.group(group)!),
  ];
  final next = switch (args.single) {
    'major' => '${major + 1}.0.0',
    'minor' => '$major.${minor + 1}.0',
    'patch' => '$major.$minor.${patch + 1}',
    'build' => '$major.$minor.$patch',
    final version when _plain.hasMatch(version) => version,
    _ => null,
  };
  if (next == null) return _usage();
  final full = '$next+${build + 1}';
  pubspec.writeAsStringSync(
    pubspecText.replaceFirst(_pubspecVersion, 'version: $full'),
  );
  settings.writeAsStringSync(
    settings.readAsStringSync().replaceFirst(
      _appVersion,
      "appVersion = '$next'",
    ),
  );
  stdout.writeln('Version $full. Tag the release v$next.');
}

void _usage() {
  stderr.writeln(
    'Usage: dart run tool/bump_version.dart major|minor|patch|build|1.2.3',
  );
  exitCode = 64;
}
