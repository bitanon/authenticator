import 'package:authenticator/shared/format.dart';
import 'package:authenticator/shared/util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('matchRank', () {
    test('ranks prefixes, then substrings, then near matches', () {
      expect(matchRank('', 'Anything'), 0);
      expect(matchRank('git', 'GitHub alice'), 0);
      expect(matchRank('ali', 'GitHub alice'), 0);
      expect(matchRank('hub', 'GitHub alice'), 1);
      expect(matchRank('gihtub', 'GitHub alice'), 2);
      expect(matchRank('githb', 'GitHub alice'), 2);
      expect(matchRank('xyz', 'GitHub alice'), isNull);
    });

    test('allows one typo from 4 characters and two from 8', () {
      expect(matchRank('gti', 'GitHub'), isNull);
      expect(matchRank('gtihub', 'GitHub'), 2);
      expect(matchRank('mikrozo', 'Microsoft'), isNull);
      expect(matchRank('mikrozoft', 'Microsoft'), 2);
    });

    test('splits words on anything but letters and digits', () {
      expect(matchRank('zür', 'Bank Zürich'), 0);
      expect(matchRank('example', 'alice@example.com'), 0);
      expect(matchRank('com', 'alice@example.com'), 0);
    });
  });

  test('countLabel', () {
    expect(countLabel(1, 'account'), '1 account');
    expect(countLabel(0, 'account'), '0 accounts');
    expect(countLabel(3, 'vault'), '3 vaults');
  });
}
