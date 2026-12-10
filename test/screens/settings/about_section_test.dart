import 'package:authenticator/screens/settings/about_section.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('About shows the version the app was built with', () {
    expect(madeByLine('1.4.0'), 'Version 1.4.0, made by Bitanon');
  });

  test('a build without a version leaves it out', () {
    expect(madeByLine(null), 'Made by Bitanon');
  });
}
