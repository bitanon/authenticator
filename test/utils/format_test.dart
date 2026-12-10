import 'package:authenticator/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('countLabel', () {
    expect(countLabel(1, 'account'), '1 account');
    expect(countLabel(0, 'account'), '0 accounts');
    expect(countLabel(3, 'vault'), '3 vaults');
  });

  test('spokenCode reads a code digit by digit', () {
    expect(spokenCode('123456'), '1 2 3 4 5 6');
  });
}
